from stage import *
import re
a=P('Audit')
g=P('To_Gemini_2')
st=P('_staging').resolve()
uid='8ceb0968-905a-4ce0-991b-e3eacc73774a'
log=st/'Audit'/f'Native_{uid}.txt'
text=log.read_text(encoding='ascii')
assert 'OPEN errors=0 warnings=0' in text and 'END hits=0 openWarnings=0' in text
expected=collections.Counter({k:n for k,n,_,_ in json.loads(P('inventory.json').read_text())})
rev=collections.Counter({k:n for k,n,_,_ in json.loads((a/'inventory_2.json').read_text())})
out=[]
for cfg in ['V8_Arms_Lowest_Panel_Mid','V8_Arms_Middle_Panel_Mid','V8_Arms_Highest_Panel_Top','V8_Interactive_Travel']:
 for r in [0,1]:
  head=cfg+' revision='+str(r)
  block=text.split(head+'\n')[1].split(head+' active=')[0]
  items=re.findall(r'^(.*?) state=(\d+) (.+)$',block,re.M)
  assert len(items)==83 and len(set(k for k,_,_ in items))==83
  assert all(P(p).parent==st/'Parts' and P(p).is_file() for _,_,p in items)
  assert collections.Counter(P(p).stem for _,_,p in items)==expected
  assert all(t in ('0','2') for _,t,_ in items)
  active=collections.Counter(P(p).stem for _,t,p in items if t=='2')
  target=(rev if r else expected).copy()
  if 'Travel' in cfg:del target['V8_31_Panel_Lock_Pin']
  assert active==target
  assert head+f' active={sum(active.values())} hits=0' in text
  out.append([cfg,r,sum(active.values()),len(active),[k for k,t,p in items if t=='0']])
for k in expected:
 assert sha(st/'Parts'/(k+'.SLDPRT'))==sha(v/'Parts'/(k+'.SLDPRT'))
print('Redirects',text.count('REDIRECT '),'rows',len(out)*83)
print(*out,sep='\n')
audit('Audit/native_post')
assert (a/'native_pre.json').read_bytes()==(a/'native_post.json').read_bytes()
print('795 SHA-256 / mtime / read-only differences = 0')
