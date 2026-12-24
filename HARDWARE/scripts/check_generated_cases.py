"""Independent software check of generated tile ROMs and FSM timing schedule.
Not a Verilog simulator. Requires NumPy (only for this optional check).
"""
import argparse
import json
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[1]

def signed(v,b):
    return v-(1<<b) if v&(1<<(b-1)) else v

def load_words(p):
    return [int(x,16) for x in p.read_text().splitlines()]

def schedule(chunks,groups):
    # Cycle-level software model of the layer schedule. The start edge already
    # transferred IDLE -> GROUP_INIT, so only subsequent compute clocks count.
    state='GROUP_INIT'; group=0; chunk=0; v1=v2=last1=last2=False
    cycles=0; addr=0; consumed=0
    while state!='DONE':
        if state=='GROUP_INIT': next_state='STREAM'
        elif state=='STREAM': next_state='DRAIN' if chunk==chunks-1 else 'STREAM'
        elif state=='DRAIN': next_state='WRITE' if v2 and last2 else 'DRAIN'
        elif state=='WRITE': next_state='DONE' if group==groups-1 else 'GROUP_INIT'
        else: raise AssertionError(state)
        if v2: consumed+=1
        if state=='WRITE': assert consumed==(group+1)*chunks
        v2,last2=v1,last1
        v1,last1=state=='STREAM',state=='STREAM' and chunk==chunks-1
        if state=='GROUP_INIT': chunk=0
        if state=='STREAM': chunk=min(chunk+1,chunks-1);addr+=1
        if state=='WRITE' and group!=groups-1: group+=1
        state=next_state;cycles+=1
        assert cycles<=groups*(chunks+5)
    assert consumed==addr==groups*chunks
    return cycles

def check(export):
    cases=sorted((ROOT/'generated').glob('*/*'))
    verified=0; checked=0
    for case in cases:
        m=json.loads((case/'case_metadata.json').read_text())
        ds,arch=m['dataset'],m['architecture']
        original=export/ds/arch
        cfg=json.loads((original/'hardware_metadata.json').read_text())
        with np.load(export/ds/'shared'/'quantized_inputs.npz') as q:
            a=q['X_test_int16'][:8].astype(np.int64)
        with np.load(original/'golden_vectors.npz') as g:
            expected={k:g[k][:8].copy() for k in g.files}
        cycles=0
        for i,spec in enumerate(m['layers'],1):
            n,outputs,tile,lanes=spec['fan_in'],spec['fan_out'],spec['tile'],spec['lanes']
            chunks,groups=spec['chunks'],spec['groups']
            output=i==len(m['layers'])
            base='output' if output else f'fc{i}'
            pb=cfg['output_logit_width'] if output else cfg['hidden_layers'][i-1]['threshold_width']
            tw=load_words(case/f'{base}_weight_tiles.mem')
            tp=load_words(case/f'{base}_param_tiles.mem')
            result=np.zeros((len(a),outputs),dtype=np.int64)
            for group in range(groups):
                params=[signed((tp[group]>>(lane*pb))&((1<<pb)-1),pb) for lane in range(lanes)]
                sums=np.zeros((len(a),lanes),dtype=np.int64)
                for chunk in range(chunks):
                    valid=min(tile,n-chunk*tile)
                    word=tw[group*chunks+chunk]
                    w=np.array([[2*((word>>(lane*tile+f))&1)-1 for f in range(valid)] for lane in range(lanes)],dtype=np.int64)
                    if i==1:
                        sums+=a[:,chunk*tile:chunk*tile+valid]@w.T
                    else:
                        matches=(a[:,None,chunk*tile:chunk*tile+valid]==w[None,:,:]).sum(axis=2)
                        sums+=2*matches-valid
                values=(sums*(1<<cfg['output_fraction_bits'])+np.array(params)) if output else np.where(sums>=params,1,-1)
                keep=min(lanes,outputs-group*lanes)
                result[:,group*lanes:group*lanes+keep]=values[:,:keep]
            if output:
                np.testing.assert_array_equal(result,expected['logits_int'])
                np.testing.assert_array_equal(result.argmax(axis=1),expected['pred_integer'])
            else:
                np.testing.assert_array_equal(np.packbits(result==1,axis=1,bitorder='little'),expected[f'h{i}_packed'])
            a=result
            ticks=schedule(chunks,groups)
            assert ticks==spec['layer_cycles']
            cycles+=ticks
        assert cycles+2*len(m['layers'])+1==m['expected_latency_cycles']
        verified+=1;checked+=len(a)
        print(f'PASS {ds}/{arch}: {len(a)} samples; software schedule {m["expected_latency_cycles"]} clocks')
    print(f'Software tiling and cycle-schedule check: {verified} configurations, {checked} records. HDL not simulated.')
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--export',type=Path,default=ROOT/'parameters')
    args=parser.parse_args()
    check(args.export.resolve())
