from pathlib import Path as P
import json,csv,hashlib,struct,io
from PIL import Image
import pymupdf as fitz
A=P('Audit')
rows=[];thumb=Image.new('RGB',(1200,900),'white')
for i,n in enumerate((A/'list.txt').read_text().splitlines()):
 d=P('DWG')/(n+'_SW.dwg');m=P('SLDDRW')/(n+'_SW.SLDDRW');f=A/'SW_Check'/(n+'_SW.pdf')
 if not d.exists() or not m.exists():continue
 b=d.read_bytes();assert b[:4]==b'AC10' and m.stat().st_size>12000
 state='原生试印待查';fmt=b[:6].decode()
 try:
  p=struct.unpack_from('<I',b,13)[0]
  for j in range(b[p+20]):
   code,off,size=struct.unpack_from('<BII',b,p+21+9*j)
   if code==2:
    im=Image.open(io.BytesIO(b[off:off+size])).convert('RGB');im.save(A/'SW_Check'/(n+'_thumb.png'))
 except Exception as e:print(str(e)[:72])
 if f.exists():
  try:
   pdf=fitz.open(f);page=pdf[0];tx=page.get_text()
   pix=page.get_pixmap(matrix=fitz.Matrix(395/page.rect.width,395/page.rect.width))
   v=Image.frombytes('RGB',(pix.width,pix.height),pix.samples);thumb.paste(v,((i%3)*400,(i//3)*300))
   state='中文试印文字可读取' if '待回签' in tx and n in tx else '原生试印中文未确认'
  except Exception as e:state='原生试印失败'
 rows.append([n,fmt,len(b),m.stat().st_size,state])
thumb.save(A/'SW_Check/overview.png')
print(*rows,sep='\n')
with (A/'native_check.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f);w.writerow(['零件','DWG版本','DWG字节数','SLDDRW字节数','中文检查']);w.writerows(rows)
