"""Queue independent post-route power estimates for generated RTL configurations."""
import argparse, json, shutil, subprocess, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--dataset',default='all')
p.add_argument('--architecture',default='all')
p.add_argument('--skip-completed',action='store_true')
p.add_argument('--vivado',default=shutil.which('vivado') or shutil.which('vivado.bat'))
a=p.parse_args()
if not a.vivado: p.error('Vivado not on PATH; load settings64.bat')
count=fail=0
for case in sorted((ROOT/'generated').glob('*/*')):
    mpath=case/'case_metadata.json'
    if not mpath.exists():continue
    ds,ar=case.parent.name,case.name
    if a.dataset not in ('all',ds) or a.architecture not in ('all',ar):continue
    count+=1
    dest=ROOT/'power_reports'/ds/ar;dest.mkdir(parents=True,exist_ok=True)
    marker=dest/'power_status.txt';report=dest/'impl_power.txt'
    if a.skip_completed and marker.exists() and marker.read_text().strip()=='ESTIMATED' and report.exists():
        print(f'SKIP {ds}/{ar}');continue
    if marker.exists():marker.unlink()
    if report.exists():report.unlink()
    latency=json.loads(mpath.read_text())['expected_latency_cycles']
    cmd=[a.vivado,'-mode','batch','-source',str(ROOT/'scripts'/'run_power.tcl'),'-tclargs',ds,ar,str(latency)]
    if sys.platform=='win32' and Path(a.vivado).suffix.lower() in ('.bat','.cmd'):cmd=['cmd.exe','/d','/c',*cmd]
    print(f'RUN POWER {ds}/{ar}',flush=True)
    with (dest/'power.log').open('w',encoding='utf-8') as log:
        result=subprocess.run(cmd,cwd=dest,stdout=log,stderr=subprocess.STDOUT)
    ok=result.returncode==0 and marker.exists() and marker.read_text().strip()=='ESTIMATED' and report.exists()
    fail+=not ok
    print(f'{"PASS" if ok else "FAIL"} | {dest}',flush=True)
print(f'Finished {count} selected cases; failed={fail}')
sys.exit(1 if fail or not count else 0)
