"""Generate per-model Verilog wrappers and tile/bank ROM initialization files.
Python 3 standard library only. Original Phase 2 exports are read-only.
"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATASETS = ['gas', 'bcdata', 'digits', 'sonar', 'statlog_heart', 'titanic', 'ucihar', 'MPJA_HAD']
ARCHS = ['64-32','128','256','256-128']
LANES, INPUT_TILE, BINARY_TILE = 8,16,32

def read_json(p):
    return json.loads(p.read_text(encoding='utf-8'))

def hex_words(p, count, width):
    a = [int(x,16) for x in p.read_text(encoding='ascii').splitlines()]
    if len(a)!=count or any(not 0<=x<(1<<width) for x in a):
        raise ValueError(f'Invalid word count or width: {p}')
    return a

def write_hex(p, words, bits):
    digits=(bits+3)//4
    p.write_text(''.join(f'{v:0{digits}X}\n' for v in words),encoding='ascii')

def ceildiv(a,b):
    return (a+b-1)//b

def pack_tiles(w,p,fan_in,fan_out,tile,lanes,param_bits):
    chunks,groups=ceildiv(fan_in,tile),ceildiv(fan_out,lanes)
    tw,tp=[],[]
    for group in range(groups):
        tp.append(sum((p[group*lanes+l] if group*lanes+l<fan_out else 0) << (l*param_bits) for l in range(lanes)))
        for chunk in range(chunks):
            tw.append(sum((((w[group*lanes+l] if group*lanes+l<fan_out else 0) >> (chunk*tile)) & ((1<<tile)-1)) << (l*tile) for l in range(lanes)))
    # Prove pack/unpack equivalence, including partial last tiles and groups.
    for n in range(fan_out):
        group,lane=divmod(n,lanes)
        reconstructed=sum(((tw[group*chunks+k]>>(lane*tile))&((1<<tile)-1))<<(k*tile) for k in range(chunks))
        assert reconstructed==w[n]
        assert (tp[group]>>(lane*param_bits))&((1<<param_bits)-1)==p[n]
    return tw,tp,chunks,groups

def literal(p):
    return json.dumps(p.resolve().as_posix())

def make_case(export,dataset,arch,samples):
    src=export/dataset/arch
    shared=export/dataset/'shared'
    meta=read_json(src/'hardware_metadata.json')
    sizes=meta['sizes']; d=sizes[0]; h1=sizes[1]; h2=sizes[2] if len(sizes)==4 else 0; c=sizes[-1]
    in_bits=meta['input_width']; lb=meta['label_width']; logits=meta['output_logit_width']; frac=meta['output_fraction_bits']
    hidden=meta['hidden_layers']; acc1=hidden[0]['acc_width']; acc2=hidden[1]['acc_width'] if h2 else 2
    for layer in hidden:
        assert layer['acc_width']==layer['threshold_width'], 'This core requires equal hidden threshold/accumulator widths'
    dst=ROOT/'generated'/dataset/arch;dst.mkdir(parents=True,exist_ok=True)
    latency=0; layer_specs=[]
    for i,(fan_in,fan_out) in enumerate(zip(sizes,sizes[1:]),start=1):
        output=i==len(sizes)-1; tile=INPUT_TILE if i==1 else BINARY_TILE
        pb=logits if output else hidden[i-1]['threshold_width']
        base='output' if output else f'fc{i}'
        w=hex_words(src/f'fc{i}_weights.mem',fan_out,fan_in)
        param=hex_words(src/f'fc{i}_{"bias" if output else "thresholds"}.mem',fan_out,pb)
        tw,tp,chunks,groups=pack_tiles(w,param,fan_in,fan_out,tile,LANES,pb)
        write_hex(dst/f'{base}_weight_tiles.mem',tw,LANES*tile)
        write_hex(dst/f'{base}_param_tiles.mem',tp,LANES*pb)
        cycles=groups*(chunks+4)
        latency+=cycles
        layer_specs.append({'layer':i,'fan_in':fan_in,'fan_out':fan_out,'tile':tile,'lanes':LANES,
                            'chunks':chunks,'groups':groups,'layer_cycles':cycles})
    latency+=2*(len(sizes)-1)+1
    total=meta['test_samples']
    count=total if samples==0 else min(samples,total)
    reportdir=ROOT/'reports'/dataset/arch;reportdir.mkdir(parents=True,exist_ok=True)
    result_path=reportdir/('rtl_full.txt' if count==total else f'rtl_smoke_{count}.txt')
    fileparam=lambda base,kind: literal(dst/f'{base}_{kind}_tiles.mem')
    (dst/'bnn_configured_top.v').write_text(f'''`timescale 1ns / 1ps
// Generated configuration: {dataset}/{arch}. Do not edit manually.
module bnn_configured_top (
    input wire i_clk, i_rst, i_start,
    input wire [{d*in_bits-1}:0] i_x_flat,
    output wire o_ready, o_busy, o_done,
    output wire [{h1-1}:0] o_hidden1,
    output wire [{max(1,h2)-1}:0] o_hidden2,
    output wire [{c*logits-1}:0] o_logits,
    output wire [{lb-1}:0] o_prediction
);
    bnn_benchmark_core #(
        .FEATURES({d}), .HIDDEN1({h1}), .HIDDEN2({h2}), .CLASSES({c}),
        .INPUT_BITS({in_bits}), .LABEL_BITS({lb}), .FC1_ACC({acc1}), .FC2_ACC({acc2}),
        .LOGIT_BITS({logits}), .BIAS_FRAC({frac}), .LANES({LANES}),
        .INPUT_TILE({INPUT_TILE}), .BINARY_TILE({BINARY_TILE}),
        .FC1_WEIGHTS({fileparam('fc1','weight')}), .FC1_PARAMS({fileparam('fc1','param')}),
        .FC2_WEIGHTS({fileparam('fc2','weight') if h2 else '"unused"'}),
        .FC2_PARAMS({fileparam('fc2','param') if h2 else '"unused"'}),
        .OUT_WEIGHTS({fileparam('output','weight')}), .OUT_PARAMS({fileparam('output','param')})
    ) u_core (
        .i_clk(i_clk), .i_rst(i_rst), .i_start(i_start), .i_x_flat(i_x_flat),
        .o_ready(o_ready), .o_busy(o_busy), .o_done(o_done),
        .o_hidden1(o_hidden1), .o_hidden2(o_hidden2), .o_logits(o_logits), .o_prediction(o_prediction)
    );
endmodule
''',encoding='utf-8')
    # Instantiate a reusable self-checking testbench using a generated wrapper.
    (dst/'tb_bnn_configured_top.sv').write_text(f'''`timescale 1ns / 1ps
module tb_bnn_configured_top;
    tb_bnn_benchmark #(
        .FEATURES({d}), .INPUT_BITS({in_bits}), .HIDDEN1({h1}), .HIDDEN2({h2}),
        .CLASSES({c}), .LOGIT_BITS({logits}), .LABEL_BITS({lb}),
        .TEST_SAMPLES({total}), .SAMPLE_LIMIT({count}), .EXPECTED_LATENCY({latency}),
        .X_FILE({literal(shared/'x_test.mem')}), .Y_FILE({literal(shared/'y_test.mem')}),
        .H1_FILE({literal(src/'golden_h1.mem')}),
        .H2_FILE({literal(src/'golden_h2.mem') if h2 else '"unused"'}),
        .LOGIT_FILE({literal(src/'golden_logits.mem')}),
        .PRED_FILE({literal(src/'pred_reference.mem')}), .RESULT_FILE({literal(result_path)})
    ) u_test();
endmodule
''',encoding='utf-8')
    config={'dataset':dataset,'architecture':arch,'sizes':sizes,'lanes':LANES,
            'input_tile':INPUT_TILE,'binary_tile':BINARY_TILE,'expected_latency_cycles':latency,
            'simulated_samples_requested':count,'test_samples':total,
            'expected_latency_ns_at_100MHz':latency*10,'layers':layer_specs}
    (dst/'case_metadata.json').write_text(json.dumps(config,indent=2)+'\n',encoding='utf-8')
    (dst/'case_config.tcl').write_text('set SIM_RESULT_FILE {'+result_path.resolve().as_posix()+'}\n',encoding='utf-8')
    print(f'{dataset:14} {arch:7} | expected {latency:4} clocks | simulation {count}/{total}',flush=True)
    return config

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--export',type=Path,default=ROOT/'parameters')
    p.add_argument('--dataset',choices=['all']+DATASETS,default='all')
    p.add_argument('--architecture',choices=['all']+ARCHS,default='all')
    p.add_argument('--samples',type=int,default=8,help='0=full test set; otherwise first N for smoke tests')
    a=p.parse_args()
    if a.samples<0: p.error('--samples must be non-negative')
    for ds in (DATASETS if a.dataset=='all' else [a.dataset]):
        for ar in (ARCHS if a.architecture=='all' else [a.architecture]):
            make_case(a.export.resolve(),ds,ar,a.samples)
