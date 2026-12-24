"""Independently unpack generated .mem/.coe files and validate the complete export."""
import argparse
import json
from pathlib import Path
import numpy as np
from convert_bnn_integer import DATASETS, ARCHS, load_npz, read_json, write_json, coe_words

def words(path, count, width):
    lines=path.read_text(encoding='ascii').splitlines()
    assert len(lines)==count,(path,len(lines),count)
    digits=(width+3)//4
    assert all(len(x)==digits for x in lines),(path,'hex width')
    v=[int(x,16) for x in lines]
    assert all(0<=x<(1<<width) for x in v),(path,'padding/width')
    return v

def unpack_binary(path, rows, cols):
    v=words(path,rows,cols)
    byte_count=(cols+7)//8
    raw=b''.join(x.to_bytes(byte_count,'little') for x in v)
    packed=np.frombuffer(raw,dtype=np.uint8).reshape(rows,byte_count)
    return (2*np.unpackbits(packed,axis=1,count=cols,bitorder='little').astype(np.int8)-1),packed

def unpack_signed(path, rows, cols, width):
    v=words(path,rows,cols*width)
    if width==16:
        raw=b''.join(x.to_bytes(cols*2,'little') for x in v)
        return np.frombuffer(raw,dtype='<i2').reshape(rows,cols)
    mask=(1<<width)-1
    sign=1<<(width-1)
    a=np.empty((rows,cols),dtype=np.int64)
    for i,word in enumerate(v):
        for j in range(cols):
            val=(word>>(j*width))&mask
            a[i,j]=val-(1<<width) if val&sign else val
    return a

def verify(root, report=None):
    checks=0
    model_count=0
    records=0
    for name in DATASETS:
        shared=root/name/'shared'
        m=read_json(shared/'input_metadata.json')
        q=load_npz(shared/'quantized_inputs.npz')
        n,d,c,lb=m['test_samples'],m['input_features'],m['classes'],m['label_width']
        x=unpack_signed(shared/'x_test.mem',n,d,16)
        y=np.asarray(words(shared/'y_test.mem',n,lb))
        np.testing.assert_array_equal(x,q['X_test_int16'])
        np.testing.assert_array_equal(y,q['y_test'])
        checks+=2
        for arch in ARCHS:
            p=root/name/arch
            cfg=read_json(p/'hardware_metadata.json')
            par=load_npz(p/'integer_parameters.npz')
            gold=load_npz(p/'golden_vectors.npz')
            # Validate every packed memory record against the NPZ representation.
            # Separately recompute a deterministic subset using pure NumPy int64
            # matmul (not the FP64-accelerated dot function in the converter).
            select=np.unique(np.linspace(0,n-1,num=min(128,n),dtype=int))
            aa=x[select].astype(np.int64)
            for i,layer in enumerate(cfg['hidden_layers'],1):
                fan_in,neurons=layer['fan_in'],layer['neurons']
                w,_=unpack_binary(p/f'fc{i}_weights.mem',neurons,fan_in)
                t=unpack_signed(p/f'fc{i}_thresholds.mem',neurons,1,layer['threshold_width']).reshape(-1)
                np.testing.assert_array_equal(w,par[f'fc{i}_weight'])
                np.testing.assert_array_equal(t,par[f'fc{i}_threshold_int'])
                stored,packed=unpack_binary(p/f'golden_h{i}.mem',n,neurons)
                np.testing.assert_array_equal(packed,gold[f'h{i}_packed'])
                aa=np.where(aa @ w.astype(np.int64).T >= t,1,-1).astype(np.int64)
                np.testing.assert_array_equal(aa,stored[select])
                checks+=4
            i=len(cfg['hidden_layers'])+1
            width=cfg['output_logit_width']
            w,_=unpack_binary(p/f'fc{i}_weights.mem',c,cfg['sizes'][-2])
            b=unpack_signed(p/f'fc{i}_bias.mem',c,1,width).reshape(-1)
            np.testing.assert_array_equal(w,par[f'fc{i}_weight'])
            np.testing.assert_array_equal(b,par[f'fc{i}_bias_int'])
            logits=unpack_signed(p/'golden_logits.mem',n,c,width)
            np.testing.assert_array_equal(logits,gold['logits_int'])
            np.testing.assert_array_equal((aa @ w.astype(np.int64).T)*(1<<cfg['output_fraction_bits'])+b,logits[select])
            pred=np.asarray(words(p/'pred_reference.mem',n,lb))
            np.testing.assert_array_equal(pred,gold['pred_integer'])
            np.testing.assert_array_equal(pred,logits.argmax(axis=1))
            np.testing.assert_array_equal(y,gold['y_test'])
            checks+=7
            for coe in p.glob('*.coe'):
                assert coe_words(coe.read_bytes())==[int(x,16) for x in coe.with_suffix('.mem').read_text().splitlines()]
                checks+=1
            model_count+=1
            records+=n
        print(f'PASS {name}: 4 configurations, {n*4} prediction records',flush=True)
    result={'configurations_verified':model_count,'prediction_memory_records_checked':records,
            'file_and_array_checks':checks,'integer_matmul_subset_per_model':'up to 128 evenly spaced samples',
            'memory_roundtrip':'PASS','rtl_simulation':'not run'}
    if report is not None:
        report.parent.mkdir(parents=True, exist_ok=True)
        write_json(report,result)
    print(json.dumps(result,indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('root',type=Path)
    p.add_argument('--report',type=Path,default=Path('reproduced/integer_validation.json'))
    a=p.parse_args()
    verify(a.root, a.report)
