from pathlib import Path as P
import shutil,json,hashlib,stat
A=P('Audit')
before=json.loads((A/'signed_before.json').read_text())
dst=P('Source_RO');dst.mkdir(exist_ok=True)
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest().upper()
log={}
for stem in (A/'list.txt').read_text().splitlines():
 name=stem+'.SLDPRT';src=P('../../../solidworks_fixed_column_V8/Parts')/name
 dig=before['Parts_4G/'+name][0]
 assert sha(src)==dig
 p=dst/name
 if not p.exists():
  with p.open('xb') as f:f.write(src.read_bytes())
  p.chmod(stat.S_IREAD)
 assert sha(p)==dig and p.stat().st_file_attributes&1
 log[name]=[dig,p.stat().st_mtime_ns,True]
print(len(log),'matched, read-only')
manifest=A/'Source_RO.json'
if manifest.exists():assert json.loads(manifest.read_text())==log
else:manifest.write_text(json.dumps(log,indent=2))

