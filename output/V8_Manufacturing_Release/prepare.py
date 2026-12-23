from stage import *
import re
root=P('_staging')
for sub in ['STEP','Audit']:
 (root/sub).mkdir(exist_ok=True)
for p in [*(v/'STEP').glob('*.step'),*(v/'Audit').glob('*.tsv'),v/'Audit/New_Parts_OCCT.json']:
 q=root/p.relative_to(v)
 shutil.copyfile(p,q)
 assert sha(p)==sha(q)
for p in P('../solidworks_fixed_column_V6/STEP').glob('*Side*Final.step'):shutil.copyfile(p,root/'STEP'/p.name)
a=next(root.glob('*.SLDASM'))
parts=list((root/'Parts').glob('*.SLDPRT'))
assert len(parts)==62 and all(sha(p)==sha(v/p.relative_to(root)) for p in parts+[a])
s=a.read_bytes()
for t in [s.decode('utf-16le','ignore'),s[1:].decode('utf-16le','ignore'),s.decode('latin1')]:
 print(t.lower().count('.sldprt'),re.findall(r'[ -~]{1,150}\.sldprt',t,re.I)[:1])
for key in ['arm-access','']:
 f='audit-v8'+('-'+key if key else '')+'.mjs'
 src=(v/f).read_text(encoding='utf8').replace('output/solidworks_fixed_column_V8','_staging').replace("'vendor_step/","'../../vendor_step/")
 if not key:
  src=src.replace('const audit=[];',P('checks.js').read_text(encoding='utf-8-sig')+'\nconst audit=[];').replace('const hits=[];','const hits=[];').replace('const result={name,l','const result={instances:list.length,name,l')
 else:src=src.replace('[4.7,5.4]','[4.7,5.4,6,8,10]')
 P(f).write_text(src,encoding='utf8')
