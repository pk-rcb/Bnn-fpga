"""Convert frozen Binarized Neural Networks to integer reference and RTL files.
Requires Python 3.10+ and NumPy. No PyTorch training or physical board required.
"""
import argparse
import csv
import hashlib
import json
import math
import re
import shutil
import zipfile
from pathlib import Path

import numpy as np

DATASETS = ['gas', 'bcdata', 'digits', 'sonar', 'statlog_heart', 'titanic', 'ucihar', 'MPJA_HAD']
ARCHS = {'64-32': [64, 32], '128': [128], '256': [256], '256-128': [256, 128]}
INPUT_BITS = 16
BIAS_FRAC = 24
EXPECTED = {'gas': (19, 10, 1107), 'bcdata': (30, 2, 114),
            'digits': (64, 10, 360), 'sonar': (60, 2, 42),
            'statlog_heart': (13, 2, 54), 'titanic': (7, 2, 179),
            'ucihar': (561, 6, 2060), 'MPJA_HAD': (34, 6, 69120)}

def read_json(p):
    return json.loads(p.read_text(encoding='utf-8'))

def write_json(p, value):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(value, indent=2, allow_nan=False) + '\n', encoding='utf-8')

def sha256(p):
    h = hashlib.sha256()
    with p.open('rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()

def load_npz(p):
    with np.load(p, allow_pickle=False) as z:
        return {k: z[k] for k in z.files}

def signed_width(lo, hi):
    """Minimum two's-complement signed width covering inclusive endpoints."""
    lo, hi = int(lo), int(hi)
    assert lo <= hi
    return max(1, 1 + max(0, hi).bit_length(), 1 + max(0, -lo-1).bit_length())

def unsigned_width(n):
    return max(1, int(n).bit_length())

def signed_fits(a, bits):
    return int(np.min(a)) >= -(1 << (bits-1)) and int(np.max(a)) < (1 << (bits-1))

def count_clip(x, frac):
    r = np.rint(np.asarray(x, dtype=np.float64) * (1 << frac))
    bad = (r < -32768) | (r > 32767)
    return int(bad.sum()), int(bad.any(axis=1).sum())

def choose_frac(dataset, xval):
    # Keep original GAS format. For all other data use finest scale that
    # covers validation data without saturation. Never choose using test data.
    if dataset == 'gas':
        return 11
    for frac in range(15, -1, -1):
        if count_clip(xval, frac)[0] == 0:
            return frac
    raise ValueError(f'{dataset}: validation range exceeds signed 16-bit integer even at scale=1')

def quantize(x, frac):
    raw = np.rint(x.astype(np.float64) * (1 << frac))
    return np.clip(raw, -32768, 32767).astype(np.int16)

def exact_dot(a, w):
    """ Mathematically exact integer dot products, accelerated with FP64 BLAS.
    Each product is integral and the maximum absolute partial sum is <2^53.
    The final result is stored as int64; no floating approximation occurs.
    """
    a = np.asarray(a)
    w = np.asarray(w)
    assert a.dtype.kind in 'iu' and w.dtype.kind in 'iu'
    bound = int(np.max(np.abs(a.astype(np.int64)))) * int(np.max(np.abs(w.astype(np.int64)))) * a.shape[1]
    assert bound < (1 << 53)
    return (a.astype(np.float64) @ w.astype(np.float64).T).astype(np.int64)

def check_inputs(d, arch, params, meta):
    sizes = [d] + ARCHS[arch] + [meta['n_classes']]
    for i, (a,b) in enumerate(zip(sizes, sizes[1:]), start=1):
        w = params[f'fc{i}_weight']
        assert w.shape == (b,a) and np.isin(w, [-1,1]).all(), (arch,i)
        if i < len(sizes)-1:
            for k in ['gamma','beta','mean','var']:
                v = params[f'bn{i}_{k}']
                assert v.shape == (b,) and np.isfinite(v).all(), (arch,i,k)
            assert (params[f'bn{i}_var'] >= 0).all()
            assert float(params[f'bn{i}_eps']) > 0
        else:
            bvec = params[f'fc{i}_bias']
            assert bvec.shape == (b,) and np.isfinite(bvec).all()
    return sizes

def fold(params, sizes, frac):
    """Normalize every hidden comparator to GE. If gamma<0 negate the row
    of binary weights and the threshold; gamma=0 is a constant from beta.
    Clamp unreachable thresholds to equivalent all-true/all-false endpoints.
    """
    layers = []
    for idx in range(len(sizes)-2):
        i = idx+1
        w = params[f'fc{i}_weight'].astype(np.int8).copy()
        gamma = params[f'bn{i}_gamma'].astype(np.float64)
        beta = params[f'bn{i}_beta'].astype(np.float64)
        mean = params[f'bn{i}_mean'].astype(np.float64)
        var = params[f'bn{i}_var'].astype(np.float64)
        eps = float(params[f'bn{i}_eps'])
        negative = gamma < 0
        zero = gamma == 0
        w[negative] *= -1
        t = mean.copy()
        t[~zero] -= (beta[~zero] * np.sqrt(var[~zero] + eps)) / gamma[~zero]
        t[negative] *= -1
        scale = (1 << frac) if idx == 0 else 1
        # Both +/-32768 possible in signed sums after applying a binary sign.
        bound = w.shape[1] * (32768 if idx == 0 else 1)
        thresholds_float = np.ceil(t * scale)
        thresholds_float[zero] = np.where(beta[zero] >= 0, -bound, bound+1)
        t_int = np.clip(thresholds_float, -bound, bound+1).astype(np.int64)
        width = signed_width(-bound, bound+1)
        assert signed_fits(t_int, width)
        layers.append({'weights': w, 'thresholds': t_int,
                       'acc_width': width, 'threshold_width': width,
                       'gamma_negative': int(negative.sum()), 'gamma_zero': int(zero.sum()),
                       'bound': bound})
    i = len(sizes)-1
    w = params[f'fc{i}_weight'].astype(np.int8).copy()
    b = np.rint(params[f'fc{i}_bias'].astype(np.float64) * (1 << BIAS_FRAC)).astype(np.int64)
    bound = w.shape[1] * (1 << BIAS_FRAC)
    width = signed_width(-bound + int(b.min()), bound + int(b.max()))
    return layers, {'weights': w, 'bias': b, 'logit_width': width}

def float_logits(x, params, sizes):
    # Independent floating-point reconstruction from binary weights and BN
    # statistics; FP64 calculation avoids near-threshold roundoff where possible.
    a = x.astype(np.float64)
    for i in range(1,len(sizes)-1):
        z = a @ params[f'fc{i}_weight'].astype(np.float64).T
        gamma = params[f'bn{i}_gamma'].astype(np.float64)
        beta = params[f'bn{i}_beta'].astype(np.float64)
        mean = params[f'bn{i}_mean'].astype(np.float64)
        var = params[f'bn{i}_var'].astype(np.float64)
        eps = float(params[f'bn{i}_eps'])
        a = np.where((z-mean)*(gamma/np.sqrt(var+eps))+beta >= 0, 1., -1.)
    i = len(sizes)-1
    return a @ params[f'fc{i}_weight'].astype(np.float64).T + params[f'fc{i}_bias'].astype(np.float64)

def infer(x, layers, final):
    a = x
    activations = []
    for layer in layers:
        z = exact_dot(a, layer['weights'])
        assert signed_fits(z, layer['acc_width'])
        a = np.where(z >= layer['thresholds'], 1, -1).astype(np.int8)
        activations.append(a)
    logits = exact_dot(a, final['weights']) * (1 << BIAS_FRAC) + final['bias']
    assert signed_fits(logits, final['logit_width'])
    return activations, logits, logits.argmax(axis=1).astype(np.int64)

def pack_binary_rows(a):
    assert a.ndim == 2 and np.isin(a, [-1,1]).all()
    packed = np.packbits(a == 1, axis=1, bitorder='little')
    return packed

def binary_hex(a):
    packed = pack_binary_rows(a)
    digits = (a.shape[1]+3)//4
    return (f'{int.from_bytes(row.tobytes(),"little"):0{digits}X}' for row in packed)

def signed_hex(a, bits):
    assert signed_fits(a, bits)
    mask = (1 << bits)-1
    digits = (bits+3)//4
    return (f'{int(v)&mask:0{digits}X}' for v in a)

def packed_signed_hex(a, bits):
    assert signed_fits(a, bits)
    width = bits*a.shape[1]
    digits = (width+3)//4
    if bits == 16:
        raw = np.ascontiguousarray(a, dtype='<i2')
        return (f'{int.from_bytes(row.tobytes(),"little"):0{digits}X}' for row in raw)
    mask = (1 << bits)-1
    return (f'{sum((int(v)&mask) << (bits*j) for j,v in enumerate(row)):0{digits}X}' for row in a)

def unsigned_hex(a, bits):
    assert np.min(a)>=0 and np.max(a)<(1<<bits)
    return (f'{int(x):0{(bits+3)//4}X}' for x in a)

def write_mem(path, lines):
    with path.open('w',encoding='ascii',newline='\n') as f:
        for line in lines:
            f.write(line + '\n')

def write_param(path, lines):
    lines = list(lines)
    write_mem(path.with_suffix('.mem'), lines)
    path.with_suffix('.coe').write_text('memory_initialization_radix=16;\nmemory_initialization_vector=\n' +
                                       ',\n'.join(lines)+';\n',encoding='ascii')

def coe_words(content):
    s = content.decode('ascii').split('memory_initialization_vector=')[1]
    return [int(i.strip(),16) for i in s.replace(';','').split(',') if i.strip()]

def decode_weights(words,n):
    return np.array([[2*((w>>i)&1)-1 for i in range(n)] for w in words],dtype=np.int8)

def decode_signed(words,bits):
    return np.array([w-(1<<bits) if w&(1<<(bits-1)) else w for w in words],dtype=np.int64)

def old_gas(coe_path, golden_path, qx, data, pred):
    # Original archived COE bit widths, unchanged. Reference data is checked.
    golden = load_npz(golden_path)
    np.testing.assert_array_equal(qx, golden['X_test_int16'])
    np.testing.assert_array_equal(data['y_test'], golden['y_test'])
    np.testing.assert_array_equal(pred, golden['pred_pytorch'])
    with zipfile.ZipFile(coe_path) as z:
        get = lambda n: coe_words(z.read(next(p for p in z.namelist() if Path(p).name==n+'.coe')))
        layers = []
        for i,n,width in [(1,19,21),(2,64,8)]:
            layers.append({'weights':decode_weights(get(f'fc{i}_weights'),n),
                           'thresholds':decode_signed(get(f'fc{i}_thresholds'),width),
                           'acc_width':width,'threshold_width':width,
                           'gamma_negative':0,'gamma_zero':0,'bound':n*(32768 if i==1 else 1)})
        final = {'weights':decode_weights(get('fc3_weights'),32),
                 'bias':decode_signed(get('fc3_bias'),32),'logit_width':32}
    a,logits,p = infer(qx,layers,final)
    np.testing.assert_array_equal(p,golden['pred_integer'])
    return layers,final,(a,logits,p)

def export_dataset(root, source, name, data, meta, frac, qval, qtest):
    dst = root / name / 'shared'
    dst.mkdir(parents=True,exist_ok=True)
    label_bits = unsigned_width(meta['n_classes']-1)
    write_mem(dst/'x_test.mem', packed_signed_hex(qtest,INPUT_BITS))
    write_mem(dst/'y_test.mem', unsigned_hex(data['y_test'],label_bits))
    np.savez_compressed(dst/'quantized_inputs.npz', X_test_int16=qtest, X_val_int16=qval,
                        y_test=data['y_test'],y_val=data['y_val'],
                        test_indices=data['test_indices'],val_indices=data['val_indices'])
    shutil.copy2(source/name/'shared'/'preprocessing.npz',dst/'preprocessing.npz')
    info = {'dataset':name,'input_width':INPUT_BITS,'input_fraction_bits':frac,
            'input_scale':1<<frac,'label_width':label_bits,
            'input_features':meta['n_features'],'classes':meta['n_classes'],
            'test_samples':len(qtest),'validation_samples':len(qval),
            'validation_min':float(data['X_val'].min()),'validation_max':float(data['X_val'].max()),
            'test_min':float(data['X_test'].min()),'test_max':float(data['X_test'].max()),
            'validation_clipped_elements':count_clip(data['X_val'],frac)[0],
            'test_clipped_elements':count_clip(data['X_test'],frac)[0],
            'test_clipped_samples':count_clip(data['X_test'],frac)[1],
            'dataset_fingerprint':meta['fingerprint'],
            'scale_selection':'frozen GAS Q5.11' if name=='gas' else 'max fractional bits with zero validation saturation',
            'rounding':'nearest, ties-to-even; saturation to signed16',
            'label_mapping':meta['labels']}
    write_json(dst/'input_metadata.json',info)
    return info

def export_model(root,name,arch,sizes,layers,final,result,pytorch,y_true,info,row,baseline):
    dst=root/name/arch
    dst.mkdir(parents=True,exist_ok=True)
    a,logits,p=result
    parameters={}
    golden={}
    layer_info=[]
    for i,layer in enumerate(layers,1):
        write_param(dst/f'fc{i}_weights',binary_hex(layer['weights']))
        write_param(dst/f'fc{i}_thresholds',signed_hex(layer['thresholds'],layer['threshold_width']))
        write_mem(dst/f'golden_h{i}.mem',binary_hex(a[i-1]))
        parameters[f'fc{i}_weight']=layer['weights']
        parameters[f'fc{i}_threshold_int']=layer['thresholds']
        golden[f'h{i}_packed']=pack_binary_rows(a[i-1])
        layer_info.append({'layer':i,'fan_in':sizes[i-1],'neurons':sizes[i],
                           'acc_width':layer['acc_width'],'threshold_width':layer['threshold_width'],
                           'comparison':'signed >=','gamma_negative_folded':layer['gamma_negative'],
                           'gamma_zero_constant':layer['gamma_zero']})
    i=len(sizes)-1
    write_param(dst/f'fc{i}_weights',binary_hex(final['weights']))
    write_param(dst/f'fc{i}_bias',signed_hex(final['bias'],final['logit_width']))
    parameters[f'fc{i}_weight']=final['weights']
    parameters[f'fc{i}_bias_int']=final['bias']
    write_mem(dst/'golden_logits.mem',packed_signed_hex(logits,final['logit_width']))
    write_mem(dst/'pred_reference.mem',unsigned_hex(p,info['label_width']))
    golden.update(logits_int=logits,pred_integer=p,pred_pytorch=pytorch,y_test=y_true)
    np.savez_compressed(dst/'integer_parameters.npz',**parameters)
    np.savez_compressed(dst/'golden_vectors.npz',**golden)
    write_json(dst/'hardware_metadata.json',{
        'dataset':name,'architecture':arch,'sizes':sizes,'input_width':INPUT_BITS,
        'input_fraction_bits':info['input_fraction_bits'],'output_fraction_bits':BIAS_FRAC,
        'output_logit_width':final['logit_width'],'label_width':info['label_width'],
        'hidden_layers':layer_info,'test_samples':len(p),'legacy_baseline':baseline,
        'encoding':'bit 1=+1, bit 0=-1; neuron/feature/class 0 in LSB; signed values two complement',
        'argmax':'first index of maximum; ties choose lowest class index',
        'results':row})
    write_json(dst/'verification.json',row)

def compare(a,b):
    return int((np.asarray(a)!=np.asarray(b)).sum())

def run(source,root,coe_path,golden_path):
    assert not root.exists() or not any(root.iterdir()), 'Output directory must be new/empty.'
    root.mkdir(parents=True,exist_ok=True)
    rows=[]
    for name in DATASETS:
        data=load_npz(source/name/'shared'/'split_vectors.npz')
        meta=read_json(source/name/'shared'/'metadata.json')
        d,c,nt=EXPECTED[name]
        assert data['X_test'].shape==(nt,d) and meta['n_classes']==c
        assert data['X_val'].shape[1]==d
        assert np.isfinite(data['X_val']).all() and np.isfinite(data['X_test']).all()
        idx = np.concatenate([data['train_indices'],data['val_indices'],data['test_indices']])
        assert len(idx)==meta['n_samples'] and len(np.unique(idx))==len(idx)
        frac=choose_frac(name,data['X_val'])
        qval,qtest=quantize(data['X_val'],frac),quantize(data['X_test'],frac)
        info=export_dataset(root,source,name,data,meta,frac,qval,qtest)
        print(f'{name}: Q{16-frac}.{frac} | validation range {info["validation_min"]:.4f}..{info["validation_max"]:.4f} | test clips={info["test_clipped_elements"]}',flush=True)
        for arch,hidden in ARCHS.items():
            path=source/name/arch
            metric=read_json(path/'metrics.json')
            ref=load_npz(path/'predictions.npz')
            pred=ref['pred_pytorch']
            np.testing.assert_array_equal(ref['y_test'],data['y_test'])
            assert pred.shape==(nt,) and (pred>=0).all() and (pred<c).all()
            correct=int((pred==data['y_test']).sum())
            assert correct==metric['correct'] and nt==metric['test_samples'] and metric['fingerprint']==meta['fingerprint']
            sizes=[d]+hidden+[c]
            baseline=name=='gas' and arch=='64-32'
            if baseline:
                layers,final,result=old_gas(coe_path,golden_path,qtest,data,pred)
                fmis=None; fvalmis=None; vmis=None; maxerr=None
            else:
                params=load_npz(path/'parameters.npz')
                assert check_inputs(d,arch,params,meta)==sizes
                assert sum(params[f'fc{i}_weight'].size for i in range(1,len(sizes)))==metric['binary_weights']
                np.testing.assert_array_equal(ref['y_val'],data['y_val'])
                np.testing.assert_array_equal(pred,ref['logits_pytorch'].argmax(axis=1))
                np.testing.assert_array_equal(ref['pred_val_pytorch'],ref['logits_val_pytorch'].argmax(axis=1))
                ftest=float_logits(data['X_test'],params,sizes)
                fval=float_logits(data['X_val'],params,sizes)
                fmis=compare(ftest.argmax(axis=1),pred)
                fvalmis=compare(fval.argmax(axis=1),ref['pred_val_pytorch'])
                maxerr=float(np.max(np.abs(ftest-ref['logits_pytorch'])))
                layers,final=fold(params,sizes,frac)
                _,_,vp=infer(qval,layers,final)
                vmis=compare(vp,ref['pred_val_pytorch'])
                result=infer(qtest,layers,final)
            _,_,p=result
            mismatches=compare(p,pred)
            integer_correct=int((p==data['y_test']).sum())
            row={'dataset':name,'architecture':arch,'test_samples':nt,'pytorch_correct':correct,
                 'integer_correct':integer_correct,'pytorch_accuracy_pct':100*correct/nt,
                 'integer_accuracy_pct':100*integer_correct/nt,
                 'accuracy_delta_pp':100*(integer_correct-correct)/nt,
                 'prediction_mismatches':mismatches,'integer_agreement_pct':100*(nt-mismatches)/nt,
                 'float_reconstruction_mismatches':fmis,'float_validation_mismatches':fvalmis,
                 'float_max_logit_abs_error':maxerr,'validation_samples':len(qval),'validation_integer_mismatches':vmis,
                 'input_bits':INPUT_BITS,'input_frac_bits':frac,'test_clipped_elements':info['test_clipped_elements'],
                 'test_clipped_samples':info['test_clipped_samples'],
                 'fc1_acc_width':layers[0]['acc_width'],'fc2_acc_width':layers[1]['acc_width'] if len(layers)==2 else None,
                 'output_logit_width':final['logit_width'],'output_frac_bits':BIAS_FRAC,
                 'negative_gamma_folded':sum(l['gamma_negative'] for l in layers),
                 'zero_gamma_constant':sum(l['gamma_zero'] for l in layers),
                 'binary_weights':metric['binary_weights'],
                 'source':'frozen_v2' if baseline else 'new_integer_conversion'}
            export_model(root,name,arch,sizes,layers,final,result,pred,data['y_test'],info,row,baseline)
            rows.append(row)
            print(f'  {arch:7} torch={correct}/{nt} integer={integer_correct}/{nt} | mismatches={mismatches} | agreement={row["integer_agreement_pct"]:.5f}% | V-mismatch={vmis} | logits={final["logit_width"]}b',flush=True)
    with (root/'quantization_results.csv').open('w',newline='',encoding='utf-8') as f:
        writer=csv.DictWriter(f,fieldnames=list(rows[0]));writer.writeheader();writer.writerows(rows)
    summary={'configurations':len(rows),'new_conversions':len(rows)-1,
             'test_predictions':sum(r['test_samples'] for r in rows),
             'prediction_mismatches':sum(r['prediction_mismatches'] for r in rows),
             'perfect_agreement_configurations':sum(r['prediction_mismatches']==0 for r in rows),
             'float_reconstruction_mismatches':sum(r['float_reconstruction_mismatches'] or 0 for r in rows),
             'total_negative_gamma_folded':sum(r['negative_gamma_folded'] for r in rows),
             'total_zero_gamma_constant':sum(r['zero_gamma_constant'] for r in rows),
             'baseline_coe_sha256':sha256(coe_path),'baseline_golden_sha256':sha256(golden_path)}
    summary['overall_integer_agreement_pct']=100*(1-summary['prediction_mismatches']/summary['test_predictions'])
    write_json(root/'summary.json',summary)
    print(json.dumps(summary,indent=2),flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--training',required=True,type=Path,help='Extracted training_v1 folder')
    p.add_argument('--output',required=True,type=Path,help='New output directory')
    p.add_argument('--baseline-coe',required=True,type=Path)
    p.add_argument('--baseline-golden',required=True,type=Path)
    a=p.parse_args()
    run(a.training,a.output,a.baseline_coe,a.baseline_golden)
