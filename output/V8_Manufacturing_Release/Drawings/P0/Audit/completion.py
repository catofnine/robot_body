from process import pn,ptitles
from sheet import *
from PIL import Image
import hashlib,csv
def digest(f):return hashlib.sha256(f.read_bytes()).hexdigest().upper()
data=json.loads((A/'features.json').read_text('utf8')) if (A/'features.json').exists() else {}
rows=[['完整图号','幅面','计划主比例','SLDDRW','PDF','DWG','PNG','孔位组数','差异或待核','原生输出情况']]
manifest=[]
for i,n in enumerate(names+pn):
 draft=n in pn
 size,den=(2,[5,5,2][pn.index(n)]) if draft else (1,4) if i in (1,2) else (2,2) if i in (0,3) else (3,2) if i==8 else (3,1)
 w,h={1:(841,594),2:(594,420),3:(420,297)}[size]
 fields=[]
 for ext,folder in [('SLDDRW','SLDDRW'),('pdf','PDF'),('dwg','DWG'),('png','Preview_PNG')]:
  native=ext in ('SLDDRW','dwg')
  if draft and native:fields.append('—');continue
  f=P('Process_Drafts' if draft else folder)/(n+('' if draft else '_SW' if native else '_VEC')+'.'+ext)
  if not f.exists():fields.append('待生成');continue
  state='已有'
  if ext=='dwg':assert f.read_bytes()[:4]==b'AC10'
  if ext=='pdf':
   with fitz.open(f) as doc:
    page=doc[0]
    assert len(doc)==1 and abs(page.rect.width/mm-w)<.1 and abs(page.rect.height/mm-h)<.1
    assert 'DRAFT' in page.get_text() and len(page.get_drawings())>30
    state='矢量'
  if ext=='png':
   with Image.open(f) as im:
    assert im.width>=w/25.4*200 and im.height>=h/25.4*200
    state=str(round(im.info['dpi'][0]))+' dpi'
  if not native:assert digest(f)==digest(P('To_Gemini_P0_Drawings')/f.name)
  fields.append(state)
  manifest.append(digest(f)+'  '+str(f))
 notes='工艺示意，待签' if draft else ('；'.join(data[n]['warnings']) or 'BOM 核对无差异') if n in data else '待原生实测'
 rows.append([n,'A'+str(size),'1:'+str(den),*fields,('—' if draft else len(data[n]['holes']) if n in data else '待测'),notes,'非原生交付项' if draft else ('待核验' if not data else '视图及详图排版见审图记录')])
for row in rows:print(' | '.join(map(str,row)))
with (A/'P0_Delivery_Check.csv').open('w',newline='',encoding='utf-8-sig') as f:csv.writer(f).writerows(rows)
if manifest:(A/'SHA256_Deliverables.txt').write_text('\n'.join(manifest),encoding='utf8')

