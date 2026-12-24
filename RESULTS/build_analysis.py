"""Build report-ready results from the verified Vivado archive and integer export.
Usage: python build_analysis.py HARDWARE_CSV QUANTIZATION_CSV REPORTS_ZIP OUTPUT_DIR
Requires matplotlib and numpy. Does not modify source files.
"""
import csv, json, re, sys, statistics, zipfile
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np

hw_path, q_path, reports_zip, target = map(Path, sys.argv[1:])
target.mkdir(parents=True, exist_ok=True)
fig_dir=target/'figures'; fig_dir.mkdir(exist_ok=True)
def load(p): return list(csv.DictReader(p.open(encoding='utf-8-sig', newline='')))
h=load(hw_path); q={(r['dataset'],r['architecture']):r for r in load(q_path)}
ds=['gas','bcdata','digits','sonar','statlog_heart','titanic','ucihar','MPJA_HAD']
names=['GAS','Breast cancer','Digits','Sonar','Statlog heart','Titanic','UCI HAR','MPJA_HAD']
arch=['64-32','128','256','256-128']
rows={}
archive=zipfile.ZipFile(reports_zip)
for r in h:
    k=(r['dataset'],r['architecture']); qr=q[k]; p='/'.join(k)+'/'
    t=lambda n:archive.read('evidence/hardware/'+p+n).decode('utf-8',errors='replace')
    assert k not in rows
    m=re.fullmatch(r'PASS samples=(\d+) total=(\d+) correct=(\d+) latency_cycles=(\d+) errors=0\s*',t('rtl_full.txt'))
    n,c,L=int(qr['test_samples']),int(qr['integer_correct']),int(r['measured_latency_cycles'])
    assert m and tuple(map(int,m.groups()))==(n,n,c,L)
    assert int(r['rtl_correct'])==c and int(r['rtl_samples'])==n and r['full_rtl_pass']=='True'
    assert L==int(r['expected_latency_cycles'])
    timing=t('impl_timing.txt'); util=t('impl_utilization.txt'); route=t('route_status.txt')
    assert 'All user specified timing constraints are met' in timing
    assert 'checking no_clock (0)' in timing and 'checking unconstrained_internal_endpoints (0)' in timing
    assert re.search(r'bnn_clk\s+\{0\.000 5\.000\}\s+10\.000\s+100\.000',timing)
    lines=timing.splitlines(); i=next(i for i,l in enumerate(lines) if 'WNS(ns)' in l and 'TNS(ns)' in l and 'WHS(ns)' in l)
    v=list(map(float,lines[i+2].split()))
    for key,j in [('wns_ns',0),('tns_ns',1),('setup_failing',2),('whs_ns',4),('ths_ns',5),('hold_failing',6),('wpws_ns',8),('tpws_ns',9),('pulse_failing',10)]:
        assert v[j]==float(r[key]),(k,key)
    assert min(v[0],v[4],v[8])>=0 and all(v[j]==0 for j in [1,2,5,6,9,10])
    for key,label in [('luts','CLB LUTs'),('registers','CLB Registers'),('bram_tiles','Block RAM Tile'),('dsps','DSPs')]:
        val=re.search(r'^\|\s*'+label+r'\s*\|\s*([\d.,]+)\s*\|',util,re.M).group(1)
        assert float(val.replace(',',''))==float(r[key])
    for key,label in [('routable_nets','# of routable nets'),('fully_routed_nets','# of fully routed nets'),('routing_errors','# of nets with routing errors')]:
        val=re.search(re.escape(label)+r'[^:\n]*:\s*([\d,]+)',route).group(1)
        assert int(val.replace(',',''))==int(r[key])
    assert r['routable_nets']==r['fully_routed_nets'] and r['routing_errors']=='0'
    assert r['timing_closed_100mhz']=='True' and r['impl_status'].startswith('ROUTED')
    assert re.search(r'Checks found:\s*0\b',t('drc.txt'))
    # Ready returns after DONE, then next start is accepted on the next edge.
    row={**r,**{key:qr[key] for key in ['pytorch_correct','pytorch_accuracy_pct','integer_correct','integer_accuracy_pct','accuracy_delta_pp','prediction_mismatches','integer_agreement_pct','binary_weights','input_bits','input_frac_bits','test_clipped_elements','output_logit_width','output_frac_bits','source']},
         'rtl_accuracy_pct':c/n*100,'rtl_integer_agreement_pct':100.0,
         'latency_us_at_100mhz':L/100,'initiation_interval_cycles_derived':L+2,
         'ideal_core_inferences_per_s_derived':100e6/(L+2),
         'lut_util_pct':100*float(r['luts'])/230400,'ff_util_pct':100*float(r['registers'])/460800,
         'bram_util_pct':100*float(r['bram_tiles'])/312,'drc_checks_found':0}
    rows[k]=row
archive.close()
assert set(rows)==set(q)=={(d,a) for d in ds for a in arch}
result=[rows[d,a] for d in ds for a in arch]
def save_csv(path,data):
    with path.open('w',encoding='utf-8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(data[0]));w.writeheader();w.writerows(data)
save_csv(target/'benchmark_consolidated.csv',result)
avg=[]
for a in arch:
    s=[rows[d,a] for d in ds]
    avg.append(dict(architecture=a,mean_rtl_accuracy_pct=statistics.mean(float(r['rtl_accuracy_pct']) for r in s),
        mean_luts=statistics.mean(float(r['luts']) for r in s),mean_registers=statistics.mean(float(r['registers']) for r in s),
        mean_bram_tiles=statistics.mean(float(r['bram_tiles']) for r in s),mean_latency_cycles=statistics.mean(float(r['measured_latency_cycles']) for r in s)))
save_csv(target/'architecture_summary.csv',avg)
total=sum(int(r['rtl_samples']) for r in result)
diff=sum(int(r['prediction_mismatches']) for r in result)
audit=dict(configurations=len(result),full_rtl_pass=len(result),timing_closed_internal_100mhz=len(result),fully_routed=len(result),drc_zero_checks=len(result),rtl_inferences=total,rtl_integer_mismatches=0,pytorch_integer_prediction_mismatches=diff,pytorch_rtl_agreement_pct=(total-diff)/total*100,rtl_correct_total=sum(int(r['rtl_correct']) for r in result),pytorch_correct_total=sum(int(r['pytorch_correct']) for r in result),sum_inference_latency_cycles=sum(int(r['rtl_samples'])*int(r['measured_latency_cycles']) for r in result))
(target/'audit_summary.json').write_text(json.dumps(audit,indent=2)+'\n')
plt.rcParams.update({'font.family':'DejaVu Sans','font.size':10,'axes.titlesize':12,'axes.labelsize':11,'figure.dpi':150,'savefig.dpi':300,'axes.spines.top':False,'axes.spines.right':False,'axes.grid':True,'axes.axisbelow':True,'grid.alpha':0.23,'grid.linewidth':0.7})
colors=['#0072B2','#009E73','#E69F00','#CC79A7']; x=np.arange(8); w=.19
def group(ax,key,label,scale=None):
    ax.grid(axis='x',visible=False)
    for i,a in enumerate(arch):
        ax.bar(x+(i-1.5)*w,[float(rows[d,a][key]) for d in ds],w,label=a,color=colors[i],edgecolor='none')
    ax.set_xticks(x,names,rotation=20,ha='right')
    ax.set_ylabel(label)
    if scale: ax.set_yscale(scale)
    else: ax.set_ylim(bottom=0)
def save(fig,n):
    fig.savefig(fig_dir/n,facecolor='white',bbox_inches='tight',pad_inches=.18)
    plt.close(fig)
fig,ax=plt.subplots(figsize=(11,5));group(ax,'rtl_accuracy_pct','Test accuracy (%)');ax.set_ylim(0,106);fig.suptitle('Quantized BNN test accuracy across eight datasets',weight='bold',fontsize=15,y=.98);ax.legend(ncol=4,loc='lower center',bbox_to_anchor=(.5,1.02),frameon=False);fig.subplots_adjust(top=.80,bottom=.19);save(fig,'01_accuracy.png')
fig,ax=plt.subplots(figsize=(11,5));group(ax,'latency_us_at_100mhz','Inference latency (µs)');fig.suptitle('RTL inference latency at the 100 MHz target',weight='bold',fontsize=15,y=.98);ax.legend(ncol=4,loc='lower center',bbox_to_anchor=(.5,1.02),frameon=False);fig.subplots_adjust(top=.80,bottom=.19);save(fig,'02_latency.png')
fig,axs=plt.subplots(3,1,figsize=(11,9.8),sharex=True)
for ax,key,label in zip(axs,['luts','registers','bram_tiles'],['CLB LUTs','Flip-flops','BRAM tiles']):group(ax,key,label)
axs[0].legend(ncol=4,loc='lower center',bbox_to_anchor=(.5,1.01),frameon=False);fig.suptitle('Post-route hardware resource utilization',weight='bold',fontsize=15,y=.99);fig.subplots_adjust(top=.89,hspace=.27,bottom=.11);save(fig,'03_resources.png')
fig,axs=plt.subplots(2,4,figsize=(14,7.5),sharey=False)
for ax,d,name in zip(axs.flat,ds,names):
    for i,a in enumerate(arch):
        r=rows[d,a];ax.scatter(r['latency_us_at_100mhz'],r['rtl_accuracy_pct'],color=colors[i],s=64,marker=['o','s','^','D'][i],label=a,zorder=4)
    ax.set_title(name,loc='left',weight='bold');ax.set_xlim(left=0);ax.set_ylim(bottom=max(0,min(rows[d,a]['rtl_accuracy_pct'] for a in arch)-5),top=min(100.5,max(rows[d,a]['rtl_accuracy_pct'] for a in arch)+5))
    ax.set_xlabel('Latency (µs)');ax.set_ylabel('Accuracy (%)')
handles,labels=axs[0,0].get_legend_handles_labels();fig.legend(handles,labels,ncol=4,loc='upper center',bbox_to_anchor=(.5,.93),frameon=False);fig.suptitle('Accuracy–latency trade-off by dataset',weight='bold',fontsize=15);fig.subplots_adjust(top=.83,wspace=.32,hspace=.42);save(fig,'04_accuracy_latency.png')
fig,ax=plt.subplots(figsize=(11,5));group(ax,'wns_ns','Worst setup slack (ns)');ax.axhline(0,color='black',linewidth=.8);fig.suptitle('Post-route worst setup slack (10 ns clock period)',weight='bold',fontsize=15,y=.98);ax.legend(ncol=4,loc='lower center',bbox_to_anchor=(.5,1.02),frameon=False);fig.subplots_adjust(top=.80,bottom=.19);save(fig,'05_timing.png')
print(json.dumps(audit,indent=2))
