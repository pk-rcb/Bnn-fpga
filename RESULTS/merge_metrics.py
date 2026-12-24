"""Join archived, audited results by dataset and architecture; never substitute missing metrics."""
from pathlib import Path
import argparse, csv, math, re, zipfile

ROOT = Path(__file__).resolve().parent
def load(path):
    with path.open(encoding='utf-8-sig',newline='') as f: rows=list(csv.DictReader(f))
    keyed={(r['dataset'],r['architecture']):r for r in rows}
    assert len(rows)==len(keyed)==32, path
    return keyed

def close(x,y):
    return math.isclose(float(x),float(y),rel_tol=1e-9,abs_tol=1e-9)

def merge():
    base=load(ROOT/'benchmark_consolidated.csv')
    cpu=load(ROOT/'cpu_latency_results.csv')
    power=load(ROOT/'power_audit.csv')
    assert set(base)==set(cpu)==set(power)
    rows=[]
    for k,r in base.items():
        c=cpu[k]; p=power[k]
        assert r['full_rtl_pass']=='True' and r['timing_closed_100mhz']=='True', k
        assert p['status']=='ESTIMATED' and all(p[v]=='True' for v in ('route_ok','timing_ok','resources_match','power_routed','log_success_marker')),k
        assert int(p['log_errors'])==0,k
        assert close(p['latency_cycles'],r['measured_latency_cycles']) and close(p['clock_mhz'],100),k
        assert close(p['interval_cycles'],r['initiation_interval_cycles_derived']),k
        assert int(c['test_samples'])==int(r['rtl_samples']),k
        assert close(c['archived_accuracy_pct'],r['pytorch_accuracy_pct']),k
        assert close(c['cpu_accuracy_pct'],r['pytorch_accuracy_pct']),k
        assert int(c['batched_prediction_mismatches'])==0 and int(c['timed_single_sample_prediction_mismatches'])==0,k
        for a,b in [('luts','luts'),('ff','registers'),('bram','bram_tiles'),('dsp','dsps')]:
            assert close(p[a],r[b]),(k,a)
        with zipfile.ZipFile(ROOT/'Vivado_Reports.zip') as reports:
            evidence=f'evidence/power/{k[0]}/{k[1]}/'
            assert reports.read(evidence+'power_status.txt').decode().strip()=='ESTIMATED',k
            rpt=reports.read(evidence+'impl_power.txt').decode()
        for label,key in [('Total On-Chip Power (W)','total_w'),('Dynamic (W)','dynamic_w'),('Device Static (W)','static_w')]:
            m=re.search(r'\|\s*'+re.escape(label)+r'\s*\|\s*([0-9.]+)\s*\|',rpt)
            assert m and close(m.group(1),p[key]),(k,label)
        m=re.search(r'\|\s*Confidence Level\s*\|\s*(\w+)\s*\|',rpt)
        assert m and m.group(1)==p['confidence'],k
        rows.append({**r,
            'cpu_latency_us_median':c['cpu_latency_us_median'],
            'cpu_accuracy_pct':c['cpu_accuracy_pct'],
            'cpu_threads':c['threads'],'cpu_batch_size':c['batch_size'],
            'cpu_model':c['cpu'],'cpu_torch_version':c['torch_version'],
            'clbs':p['clb'],'power_total_on_chip_w_estimated':p['total_w'],
            'power_dynamic_w_estimated':p['dynamic_w'],
            'power_device_static_w_estimated':p['static_w'],
            'power_confidence':p['confidence'],
            'power_start_probability_numerator':p['activity_start_prob_numerator'],
            'power_method':p['estimate_method'],
            'cpu_to_core_latency_ratio':float(c['cpu_latency_us_median'])/float(r['latency_us_at_100mhz'])})
    return rows

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,default=ROOT.parent/'reproduced'/'benchmark_complete.csv')
    args=parser.parse_args()
    rows=merge()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    with args.output.open('w',encoding='utf-8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    print(f'Validated and joined {len(rows)} configurations: {args.output}')
