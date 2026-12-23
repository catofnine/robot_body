from stage import *
import subprocess,math,re
a=P('Audit')
rows2=json.loads((a/'inventory_2.json').read_text())
old=json.loads(P('measure.json').read_text())
records=[]
for k,q,g,fn in rows2:
 if not g:continue
 p=P(fn)
 assert p.name==f'{k}_QTY{q}.step' and p.resolve().is_relative_to(P('STEP_2').resolve())
 b=p.read_bytes()
 assert b'AUTOMOTIVE_DESIGN' in b[:4096] and b'MANIFOLD_SOLID_BREP' in b and b'CLOSED_SHELL' in b
 assert sha(p)==sha(P('_staging/STEP')/(k+'.step'))==sha(v/'STEP'/(k+'.step'))
 assert (v/'Parts'/(k+'.SLDPRT')).is_file()
 r=subprocess.run(['node','../../mcp_server/occt_worker.cjs'],input=json.dumps(dict(operation='inspect',file=str(p.resolve()))),capture_output=True,text=True)
 assert r.returncode==0,(k,r.stderr[-400:])
 t=json.loads(r.stdout)
 assert t['kernel']=='occt.ts' and t['volume_mm3']>0 and math.isclose(t['volume_mm3'],old[k]['volume_mm3'],rel_tol=1e-8)
 for name in ['min_mm','max_mm','size_mm']:
  assert max(abs(x-y) for x,y in zip(t[name],old[k][name]))<1e-5
 density=1.41 if 'POM' in k else 2.81 if k[3:5] in ('06','12') else 2.70 if g=='C' else 7.85
 records.append(dict(part=k,qty=q,group=g,file=fn,sha256=sha(p),staging_2009_sha256=sha(P('_staging/Parts')/(k+'.SLDPRT')),native_v8_sha256=sha(v/'Parts'/(k+'.SLDPRT')),kg=t['volume_mm3']*density*q/1e6,**t))
 print(k,q,flush=True)
assert len(records)==len(list(P('STEP_2').rglob('*.step')))==31
assert sum(x['qty'] for x in records)==35 and round(sum(x['kg'] for x in records),4)==267.8753
source=P('_staging/Audit/Native_8ceb0968-905a-4ce0-991b-e3eacc73774a.txt')
txt=source.read_text('ascii')
states={}
for cfg in ['V8_Arms_Lowest_Panel_Mid','V8_Arms_Middle_Panel_Mid','V8_Arms_Highest_Panel_Top','V8_Interactive_Travel']:
 head=cfg+' revision=1'
 block=txt.split(head+'\n')[1].split(head+' active=')[0]
 items=re.findall(r'^(.*?) state=(\d+) (.+)$',block,re.M)
 active=collections.Counter(P(p).stem for _,t,p in items if t=='2')
 target=collections.Counter({k:q for k,q,_,_ in rows2})
 if 'Travel' in cfg:del target['V8_31_Panel_Lock_Pin']
 assert len(items)==83 and active==target and all(active[row['part']]==row['qty'] for row in records)
 assert head+f' active={sum(active.values())} hits=0' in txt
 states[cfg]=dict(active=sum(active.values()),hits=0,step_types=31,step_qty=35)
out=dict(scope='Archived temporary suppression only. Does not certify the reopened assembly.',source=str(source),source_hash=sha(source),states=states,steps=records)
(a/'STEP_2_OCCT_Recheck.json').write_text(json.dumps(out,indent=2),encoding='utf8')
with (a/'STEP_2_OCCT_Recheck.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.DictWriter(f,fieldnames=records[0].keys());w.writeheader();w.writerows(records)
for group in 'ABC':
 parts=[x for x in records if x['group']==group]
 print(group,len(parts),sum(x['qty'] for x in parts),round(sum(x['kg'] for x in parts),4))
print(states)

