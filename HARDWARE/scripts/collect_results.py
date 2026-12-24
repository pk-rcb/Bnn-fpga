"""Extract measured Vivado metrics and simulation status; missing values stay blank."""
import csv
import json
import re
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]

def read(p):
    return p.read_text(encoding='utf-8',errors='replace') if p.exists() else ''

def utilization(text):
    result={}
    for line in text.splitlines():
        if not line.strip().startswith('|'): continue
        fields=[x.strip() for x in line.strip().strip('|').split('|')]
        if len(fields)<2: continue
        key=fields[0].rstrip('*').strip()
        for target,aliases in {'luts':['CLB LUTs','Slice LUTs'],'registers':['CLB Registers','Slice Registers'],
                               'bram_tiles':['Block RAM Tile'],'dsps':['DSPs']}.items():
            if target not in result and key in aliases:
                try: result[target]=float(fields[1].replace(',',''))
                except ValueError: pass
    return result

def timing(text):
    lines=text.splitlines()
    for i,line in enumerate(lines):
        if 'WNS(ns)' in line and 'TNS(ns)' in line and 'WHS(ns)' in line:
            for candidate in lines[i+1:i+8]:
                parts=candidate.split()
                if len(parts)<8: continue
                try:
                    values=[float(x) for x in parts[:8]]
                    result={'wns_ns':values[0],'tns_ns':values[1],'setup_failing':int(values[2]),
                            'whs_ns':values[4],'ths_ns':values[5],'hold_failing':int(values[6])}
                    if len(parts)>=12:
                        result.update(wpws_ns=float(parts[8]),tpws_ns=float(parts[9]),pulse_failing=int(float(parts[10])))
                    return result
                except ValueError: continue
    return {}

def route(text):
    v={}
    for key,pat in {'routable_nets':'# of routable nets','fully_routed_nets':'# of fully routed nets',
                    'routing_errors':'# of nets with routing errors'}.items():
        m=re.search(re.escape(pat)+r'[^:\n]*:\s*([\d,]+)',text,re.I)
        if m: v[key]=int(m.group(1).replace(',',''))
    return v

def result_marker(text):
    m=re.search(r'PASS samples=(\d+) total=(\d+) correct=(\d+) latency_cycles=(\d+) errors=0',text)
    return tuple(map(int,m.groups())) if m else None

rows=[]
for case in sorted((ROOT/'generated').glob('*/*')):
    p=case/'case_metadata.json'
    if not p.exists(): continue
    m=json.loads(p.read_text())
    ds,ar=m['dataset'],m['architecture']
    report=ROOT/'reports'/ds/ar
    full=result_marker(read(report/'rtl_full.txt'))
    full_ok=full is not None and full[0]==full[1]==m['test_samples'] and full[3]==m['expected_latency_cycles']
    status=read(report/'impl_status.txt').strip()
    measured=utilization(read(report/'impl_utilization.txt'))
    timings=timing(read(report/'impl_timing.txt'))
    routes=route(read(report/'route_status.txt'))
    row={'dataset':ds,'architecture':ar,'expected_latency_cycles':m['expected_latency_cycles'],
         'full_rtl_pass':full_ok,'rtl_samples':full[0] if full_ok else None,
         'rtl_correct':full[2] if full_ok else None,
         'measured_latency_cycles':full[3] if full_ok else None,
         'impl_status':status or 'not run'}
    row.update({f'synth_{k}':v for k,v in utilization(read(report/'synth_utilization.txt')).items()})
    row.update(measured);row.update(timings);row.update(routes)
    # Closure only when a routed report has zero setup, hold and pulse failures,
    # nonnegative slacks, and all routable nets actually routed without errors.
    if status.startswith('ROUTED') and all(k in timings for k in ('wns_ns','whs_ns','setup_failing','hold_failing','wpws_ns','pulse_failing')) and all(k in routes for k in ('routable_nets','fully_routed_nets','routing_errors')):
        row['timing_closed_100mhz']=(timings['wns_ns']>=0 and timings['whs_ns']>=0 and timings['wpws_ns']>=0 and timings['setup_failing']==0 and timings['hold_failing']==0 and timings['pulse_failing']==0 and routes['routable_nets']==routes['fully_routed_nets'] and routes['routing_errors']==0)
    else:
        row['timing_closed_100mhz']=None
    rows.append(row)
if rows:
    dest=ROOT/'reports'/'benchmark_hardware_results.csv'
    keys=list(dict.fromkeys(k for r in rows for k in r))
    with dest.open('w',newline='',encoding='utf-8') as f:
        w=csv.DictWriter(f,fieldnames=keys);w.writeheader();w.writerows(rows)
    print(f'Collected {len(rows)} configurations: {dest}')
else:
    print('No generated cases yet.')
