"""Queue generated models in separate Vivado batch processes, saving logs.
Run from a Vivado settings64 command prompt. Standard library only.
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]

def run(mode,dataset,architecture,vivado):
    script=ROOT/'scripts'/('run_simulation.tcl' if mode=='sim' else 'run_implementation.tcl')
    log=ROOT/'logs'/dataset/architecture
    log.mkdir(parents=True,exist_ok=True)
    command=[vivado,'-mode','batch','-source',str(script),'-tclargs',dataset,architecture]
    # A new working directory isolates vivado.jou, vivado.log, and transient files.
    # Windows subprocess can execute .bat wrappers; cmd /c is explicit there.
    if sys.platform=='win32' and Path(vivado).suffix.lower() in ('.bat','.cmd'):
        command=['cmd.exe','/d','/c',*command]
    with (log/f'{mode}.log').open('w',encoding='utf-8') as f:
        print(f'RUN {mode}: {dataset}/{architecture}',flush=True)
        result=subprocess.run(command,cwd=log,stdout=f,stderr=subprocess.STDOUT)
    print(f'EXIT {result.returncode} | {log}/{mode}.log',flush=True)
    return result.returncode

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('mode',choices=['sim','impl'])
    p.add_argument('--dataset',default='all')
    p.add_argument('--architecture',default='all')
    p.add_argument('--vivado',default=shutil.which('vivado') or shutil.which('vivado.bat'))
    p.add_argument('--skip-completed',action='store_true',help='Skip existing successful result markers for the exact sample limit or routed run.')
    a=p.parse_args()
    if not a.vivado: p.error('Vivado not on PATH. Call Vivado settings64.bat or supply --vivado.')
    cases=[x for x in sorted((ROOT/'generated').glob('*/*')) if (x/'case_metadata.json').exists()
           and (a.dataset=='all' or x.parent.name==a.dataset)
           and (a.architecture=='all' or x.name==a.architecture)]
    if not cases: p.error('No matching generated cases; run generate_cases.py.')
    failures=0
    import json
    for case in cases:
        ds,ar=case.parent.name,case.name
        report=ROOT/'reports'/ds/ar
        if a.skip_completed:
            m=json.loads((case/'case_metadata.json').read_text())
            if a.mode=='sim':
                n=m['simulated_samples_requested']
                marker=report/('rtl_full.txt' if n==m['test_samples'] else f'rtl_smoke_{n}.txt')
                if marker.exists() and marker.read_text().startswith(f'PASS samples={n} '):
                    print(f'SKIP {ds}/{ar}',flush=True);continue
            elif (report/'impl_status.txt').exists() and (report/'impl_status.txt').read_text().startswith('ROUTED') and (report/'impl_timing.txt').exists():
                print(f'SKIP {ds}/{ar}',flush=True);continue
        failures += bool(run(a.mode,ds,ar,a.vivado))
    print(f'Finished {len(cases)} selected cases; failed={failures}')
    sys.exit(bool(failures))
