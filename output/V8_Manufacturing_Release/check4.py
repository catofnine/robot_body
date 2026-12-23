from stage import *
import re
a=P('Audit')
made=json.loads((a/'inventory_2.json').read_text())
meas=json.loads(P('measure.json').read_text())
st=P('_staging').resolve()
expected=collections.Counter({k:n for k,n,_,_ in json.loads(P('inventory.json').read_text())})
rev=collections.Counter({k:n for k,n,_,_ in made})
records=[]
for k,n,g,p in made:
 if not g:continue
 f=P(p)
 assert f.is_file() and f.name==k+f'_QTY{n}.step' and sha(f)==sha(v/'STEP'/(k+'.step'))==sha(P(meas[k]['file_path']))
 density=1.41 if 'POM' in k else 2.81 if k[3:5] in ('06','12') else 2.70 if g=='C' else 7.85
 records.append(dict(part=k,qty=n,step=str(f),hash=sha(f),kg=meas[k]['volume_mm3']*density*n/1e6))
assert len(records)==len(list(P('STEP_2').rglob('*.step')))==31
assert sum(r['qty'] for r in records)==35 and round(sum(r['kg'] for r in records),4)==267.8753
for k in expected:assert sha(st/'Parts'/(k+'.SLDPRT'))==sha(v/'Parts'/(k+'.SLDPRT'))
print('STEP_2',len(records),sum(r['qty'] for r in records),sum(r['kg'] for r in records))
log=a/'Interference_V8_4Gusset.txt'
out=[]
if log.exists():
 text=log.read_text('ascii')
 assert 'COMPLETE hits=0 warnings=0' in text
 for cfg in ['V8_Arms_Lowest_Panel_Mid','V8_Arms_Middle_Panel_Mid','V8_Arms_Highest_Panel_Top','V8_Interactive_Travel']:
  head=cfg+' revision=1'
  block=text.rsplit(head+'\n',1)[1].split(head+' active=')[0]
  items=re.findall(r'^(.*?) state=(\d+) (.+)$',block,re.M)
  assert len(items)==83 and len(set(k for k,_,_ in items))==83
  assert all(P(p).parent==st/'Parts' and P(p).is_file() for _,_,p in items)
  assert collections.Counter(P(p).stem for _,_,p in items)==expected
  assert all(t in ('0','2') for _,t,_ in items)
  active=collections.Counter(P(p).stem for _,t,p in items if t=='2')
  target=rev.copy()
  if 'Travel' in cfg:del target['V8_31_Panel_Lock_Pin']
  assert active==target and all(active[r['part']]==r['qty'] for r in records)
  assert head+f' active={sum(active.values())} hits=0' in text
  out.append([cfg,sum(active.values()),len(active),[k for k,t,p in items if t=='0']])
 print(*out,sep='\n')
(a/'4g_consistency.json').write_text(json.dumps(dict(steps=records,poses=out),indent=2))
audit('Audit/4g_after')
assert (a/'4g_before.json').read_bytes()==(a/'4g_after.json').read_bytes()
print('795 SHA-256 / mtime / read-only differences = 0')
