from pathlib import Path as P
from PIL import Image
import pymupdf as pdf,hashlib,json,csv,datetime
A=P('Audit');gem=P('To_Gemini_P0_Drawings')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest().upper()
names=(A/'list.txt').read_text().splitlines()
expected=[8,1,2,3,4,5,6,7,9]
for root in [P('PDF'),P('Process_Drafts')]:
 for f in root.glob('*.pdf'):
  d=pdf.open(f);s=d[0].get_text();assert 'REV 1' in s and 'DRAFT' in s
  if root.name=='PDF':
   i=names.index(f.stem[:-4]);assert int(s.splitlines()[0].split()[-1])==expected[i]
   if i in [0,8]:assert '19804' not in s
   if i in [1,2]:assert all(t in s for t in ['1275','R15','顶板厚 12','管壁 10','清根槽','90°','≤ 8'])
  im=(P('Preview_PNG') if root.name=='PDF' else root)/(f.stem+'.png')
  pic=Image.open(im);assert pic.info['dpi'][0]>=200;pic.verify()
  for q in [f,im]:assert sha(q)==sha(gem/q.name)
  print(s.splitlines()[0],f.name,'OK')
assert len(list(gem.glob('*.pdf')))==len(list(gem.glob('*.png')))==12
assert sha(P('../Audit/P0_Feature_Check.csv'))==sha(gem/'P0_Feature_Check.csv')
(A/'SHA256_review.txt').write_text('\n'.join(sha(f)+'  '+f.name for f in sorted(gem.iterdir())),encoding='utf8')
manifest=json.loads(P('../../../Audit/4g_before.json').read_text('utf8'))
assert len(manifest)==795
issues=[]
for d,f,digest,ro,t in manifest:
 p=P('../../../..')/d/f;st=p.stat()
 ts=datetime.datetime.fromtimestamp(st.st_mtime_ns//10**9,datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%S')+f'.{st.st_mtime_ns%10**9//100:07d}Z'
 if sha(p)!=digest or str(bool(st.st_file_attributes&1))!=ro or ts!=t:issues.append(str(p))
print('History',len(manifest),'diff',len(issues))
(A/'historical_check.json').write_text(json.dumps(dict(checked=len(manifest),differences=issues)))
assert not issues

