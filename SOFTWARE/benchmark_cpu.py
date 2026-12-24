"""Benchmark pre-binarized PyTorch inference (single CPU thread, batch=1).
No retraining; excludes preprocessing, loading and weight binarization.
"""
import argparse, csv, json, platform, statistics, time
from pathlib import Path
import numpy as np
import torch
import torch.nn.functional as F

DS=['gas','bcdata','digits','sonar','statlog_heart','titanic','ucihar','MPJA_HAD']
ARCH=['64-32','128','256','256-128']
def gas_parameters(path):
    checkpoint=torch.load(path,map_location='cpu',weights_only=True)
    state=checkpoint.get('model_state_dict',checkpoint)
    out={}
    for i in (1,2,3):
        w=state[f'fc{i}.weight'].detach().cpu().numpy()
        out[f'fc{i}_weight']=np.where(w>=0,1,-1).astype(np.int8)
        if i<3:
            for k,s in [('gamma','weight'),('beta','bias'),('mean','running_mean'),('var','running_var')]:
                out[f'bn{i}_{k}']=state[f'bn{i}.{s}'].detach().cpu().numpy()
            out[f'bn{i}_eps']=1e-5
    out['fc3_bias']=state['fc3.bias'].detach().cpu().numpy()
    return out

def make_infer(params, ar):
    layers=len(ar.split('-'))+1
    def tensor(key): return torch.tensor(params[key],dtype=torch.float32,device='cpu')
    weights=[tensor(f'fc{i}_weight') for i in range(1,layers+1)]
    for w in weights:
        assert torch.all((w==1)|(w==-1))
    b=tensor(f'fc{layers}_bias')
    bn=[(tensor(f'bn{i}_mean'),tensor(f'bn{i}_var'),tensor(f'bn{i}_gamma'),tensor(f'bn{i}_beta'),float(params[f'bn{i}_eps'])) for i in range(1,layers)]
    def infer(x):
        for w,(mean,var,gamma,beta,eps) in zip(weights[:-1],bn):
            x=F.linear(x,w)
            x=F.batch_norm(x,mean,var,gamma,beta,training=False,eps=eps)
            x=torch.where(x>=0,1.0,-1.0)
        return F.linear(x,weights[-1],b).argmax(dim=1)
    return infer

def cpu_name():
    p=Path('/proc/cpuinfo')
    if p.exists():
        for line in p.read_text().splitlines():
            if line.startswith('model name'): return line.split(':',1)[1].strip()
    return platform.processor() or platform.machine()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--training-root',type=Path,required=True)
    p.add_argument('--gas-checkpoint',type=Path,help='Required only for GAS 64-32; supply the original trusted checkpoint')
    p.add_argument('--output',type=Path,default=Path('cpu_latency_results.csv'))
    p.add_argument('--dataset',choices=['all']+DS,default='all')
    p.add_argument('--architecture',choices=['all']+ARCH,default='all')
    p.add_argument('--calls',type=int,default=1024)
    p.add_argument('--repeats',type=int,default=7)
    a=p.parse_args()
    if a.calls<1 or a.repeats<1: p.error('calls and repeats must be positive')
    if a.dataset in ('all','gas') and a.architecture in ('all','64-32'):
        if a.gas_checkpoint is None or not a.gas_checkpoint.is_file():
            p.error('GAS 64-32 requires the original GAS_BNN_verified.pth checkpoint; select another configuration or supply --gas-checkpoint')
    torch.set_num_threads(1); torch.set_num_interop_threads(1)
    meta={'cpu':cpu_name(),'os':platform.platform(),'torch_version':torch.__version__,'threads':1,'batch_size':1,'warmup_calls':200,'calls_per_repeat':a.calls,'repeats':a.repeats,'method':'pre-binarized float32 weights; PyTorch linear, BN, sign, argmax; inference_mode; preprocessed inputs; no load/preprocessing'}
    rows=[]
    with torch.inference_mode():
        for ds in DS:
            if a.dataset not in ('all',ds): continue
            s=a.training_root/ds/'shared'/'split_vectors.npz'
            with np.load(s) as z:
                X=torch.from_numpy(np.ascontiguousarray(z['X_test'],dtype=np.float32))
                truth=z['y_test'].copy()
            # Same randomly sampled test rows for every architecture of a dataset.
            indices=np.random.default_rng(42).integers(0,len(X),size=a.calls)
            samples=[X[int(i):int(i)+1] for i in indices]
            for ar in ARCH:
                if a.architecture not in ('all',ar): continue
                model=a.training_root/ds/ar
                if (ds,ar)==('gas','64-32'): params=gas_parameters(a.gas_checkpoint)
                else:
                    with np.load(model/'parameters.npz') as z: params={k:z[k] for k in z.files}
                infer=make_infer(params,ar)
                with np.load(model/'predictions.npz') as z: ref=z['pred_pytorch'].copy()
                pred=torch.cat([infer(v) for v in X.split(1024)]).numpy()
                # Check both full dataset (batched) and exact single-sample timed inputs.
                mismatch=int(np.count_nonzero(pred!=ref))
                single=torch.cat([infer(v) for v in samples]).numpy()
                single_mismatch=int(np.count_nonzero(single!=ref[indices]))
                for i in range(200): infer(samples[i%len(samples)])
                times=[]
                for _ in range(a.repeats):
                    t0=time.perf_counter_ns()
                    for v in samples: infer(v)
                    times.append((time.perf_counter_ns()-t0)/len(samples)/1000)
                med=statistics.median(times)
                row={'dataset':ds,'architecture':ar,'cpu_latency_us_median':med,
                    'cpu_latency_us_min_repeat_mean':min(times),'cpu_latency_us_max_repeat_mean':max(times),
                    'repeat_means_us':json.dumps(times),'batch_size':1,'threads':1,'test_samples':len(X),
                    'cpu_accuracy_pct':100*float(np.mean(pred==truth)),'archived_accuracy_pct':100*float(np.mean(ref==truth)),
                    'batched_prediction_mismatches':mismatch,'timed_single_sample_prediction_mismatches':single_mismatch,
                    'cpu':meta['cpu'],'torch_version':str(torch.__version__)}
                print(f'{ds:15s} {ar:7s} | {med:9.3f} us | mismatches full={mismatch}, timed={single_mismatch}',flush=True)
                rows.append(row)
                a.output.parent.mkdir(parents=True,exist_ok=True)
                with a.output.open('w',newline='',encoding='utf-8') as f:
                    w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
                a.output.with_suffix('.json').write_text(json.dumps(meta,indent=2)+'\n')
    print(f'Finished {len(rows)} cases; saved {a.output}')
    if any(r['batched_prediction_mismatches'] or r['timed_single_sample_prediction_mismatches'] for r in rows):
        print('WARNING: CPU prediction differences found; inspect before using as exact original model timing comparison.')
if __name__=='__main__': main()
