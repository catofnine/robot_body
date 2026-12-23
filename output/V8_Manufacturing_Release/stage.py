from pathlib import Path as P
import csv,hashlib,shutil,collections,json,sys,datetime
v=P('../solidworks_fixed_column_V8')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest().upper()
def rows(p):return list(csv.DictReader(p.open(encoding='utf-8-sig')))
def audit(label):
 base=rows(P('../solidworks_fixed_column_V8_FEA/Audit/Historical_State_Before.csv'))
 old={(a['Version'],a['Path']):(a['Hash'],a['ReadOnly'],a['Modified']) for a in base}
 now={}
 for folder in sorted(set(k[0] for k in old)):
  root=P('..')/folder
  for p in root.rglob('*'):
   if not p.is_file():continue
   st=p.stat()
   sec,ns=divmod(st.st_mtime_ns,10**9)
   ts=datetime.datetime.utcfromtimestamp(sec).isoformat()+f'.{ns//100:07d}Z'
   now[folder,str(p.relative_to(root))]=sha(p),str(bool(st.st_file_attributes&1)),ts
 assert all(P(k[1]).name.startswith("~$") for k in set(now)-set(old))
 now={k:t for k,t in now.items() if k in old}
 diff=[k for k in set(old)|set(now) if old.get(k)!=now.get(k)]
 print(label,len(now),len(diff),diff[:3])
 P(label+'.json').write_text(json.dumps([list(k)+list(t) for k,t in sorted(now.items())],ensure_ascii=False),encoding='utf8')
 assert len(now)==795 and not diff
if __name__=='__main__':
 if len(sys.argv)>1:audit('after');quit()
 audit('before')
 st=P('_staging')
 m={s[66:]:s[:64] for s in (v/'SHA256_V8.txt').read_text(encoding='utf-8-sig').splitlines() if s}
 qty=collections.Counter(P(s[7:]).stem.replace('Unified_Flange','Unified_Flange_RevA') for s in (v/'Audit/SolidWorks_V8_native.txt').read_text(errors='ignore').splitlines() if s.startswith('INSERT '))
 assert set(qty)=={p.stem for p in (v/'Parts').glob('[!~]*.SLDPRT')}
 for p in [*v.glob('[!~]*.SLDASM'),*(v/'Parts').glob('[!~]*.SLDPRT')]:
  a=p.relative_to(v)
  q=st/a
  q.parent.mkdir(exist_ok=True,parents=True)
  shutil.copyfile(p,q)
  assert sha(q)==m[str(a)]
 data=[]
 for k,n in sorted(qty.items()):
  id=k[3:5]
  g='A' if id in ('02','13','15') else 'C' if id in ('06','12','28','29') or 'POM' in k else 'B' if id in ('01','06','17','25','26','27','32','35') or 'Pedestal' in k or 'Float' in k else ''
  f=''
  if g:
   p=v/'STEP'/(k+'.step')
   f=P('STEP')/dict(A='A_Weldment_GantryMill',B='B_CNC_Steel',C='C_CNC_Alu_POM')[g]/f'{k}_QTY{n}.step'
   f.parent.mkdir(parents=True,exist_ok=True)
   shutil.copyfile(p,f)
   assert sha(f)==m[str(p.relative_to(v))]
   b=f.read_bytes()
   print(k,b.count(b'MANIFOLD_SOLID_BREP'),b.count(b'CLOSED_SHELL'),b'AUTOMOTIVE_DESIGN' in b[:1500])
  data.append([k,n,g,str(f)])
 P('inventory.json').write_text(json.dumps(data,indent=1))
 print(len(qty),sum(qty.values()))


