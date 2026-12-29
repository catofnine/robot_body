from pathlib import Path as P
import pymupdf as fitz,csv,sys
from PIL import Image
base=P(__file__).resolve().parents[3]
files=[f for x in ['P0/Rev5','P1/Rev2','P1-B/Rev1','P1-C/Rev1'] for f in sorted((base/x/'PDF').glob('*.pdf'))]
assert len(files)==25
sheet=Image.new('RGB',(1200,2565),'white')
with P(__file__).with_name('Line_Text_Check.csv').open('w',encoding='utf-8-sig',newline='') as file:
 w=csv.writer(file);w.writerow(['PDF','文字数','文字框重叠','越界','遮罩前相交','可见线压字','DPI','状态'])
 for i,path in enumerate(files):
  doc=fitz.open(path);p=doc[0];d=p.get_drawings()
  boxes=[(fitz.Rect(b['bbox']),b['text']) for x in p.get_text('dict')['blocks'] for l in x.get('lines',[]) for b in l['spans'] if b['text'].strip()]
  masks=[(x['seqno'],x['rect']) for x in d if x['fill']==(1,1,1)]
  overlaps=[(s,t) for j,(a,s) in enumerate(boxes) for b,t in boxes[:j] if (a&b).get_area()>.001]
  out=sum(a not in p.rect for a,s in boxes)+sum(x['rect'] not in p.rect for x in d)
  hits=0;bad=[]
  for a,s in boxes:
   seq=max([i for i,r in masks if a in r]+[-1])
   for x in d:
    if x['type'] not in ('s','fs'):continue
    k=x['width']/2;R=a+(-k,-k,k,k)
    if not R.intersects(x['rect']+(-.01,-.01,.01,.01)):continue
    for v in x['items']:
     if v[0]=='l':lines=[v[1:]]
     elif v[0]=='c':
      _,b,c,e,f=v
      pts=[b*(1-u)**3+c*(3*u*(1-u)**2)+e*(3*u*u*(1-u))+f*u**3 for u in [j/32 for j in range(33)]]
      lines=zip(pts,pts[1:])
     else:continue
     for b,c in lines:
      lo=0;hi=1
      for o,l,h,t in [(b.x,R.x0,R.x1,c.x-b.x),(b.y,R.y0,R.y1,c.y-b.y)]:
       if abs(t)<1e-7:
        if not l<=o<=h:hi=-1
       else:
        v1,v2=sorted(((l-o)/t,(h-o)/t));lo=max(lo,v1);hi=min(hi,v2)
      if hi>=lo:
       hits+=1
       if seq<=x['seqno']:bad.append(s)
  png=path.with_suffix('.png') if False else path.parent.parent/'Preview_PNG'/(path.stem+'.png')
  dpi=round(Image.open(png).info['dpi'][0])
  print(path.stem,len(overlaps),out,hits,len(bad),bad[:4],overlaps[:2])
  w.writerow([path.name,len(boxes),len(overlaps),out,hits,len(bad),dpi,'DRAFT / 询价评审版，严禁下料与投产'])
  pix=p.get_pixmap(matrix=fitz.Matrix(398/p.rect.width,398/p.rect.width))
  sheet.paste(Image.frombytes('RGB',(pix.width,pix.height),pix.samples),(i%3*400,i//3*285))
if '--preview' in sys.argv:sheet.save('tmp/r5/proof.png')

