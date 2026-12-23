from pathlib import Path as P
from reportlab.pdfgen.canvas import Canvas
from reportlab.pdfbase import pdfmetrics as fm
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.units import mm
from reportlab.lib.colors import HexColor
import pymupdf as fitz
import math,sys,json,shutil
from bom import A,names
for name,file in [('cn','msyh'),('bd','msyhbd')]:fm.registerFont(TTFont(name,'C:/Windows/Fonts/'+file+'.ttc'))
ink='#102737';dim='#215168';teal='#006860';lt='#91ADB6';red='#B32A13';muted='#445D6A'
bom=json.loads((A/'BOM_P0.json').read_text('utf8'))
def num(v):return ('%.4f'%v).rstrip('0').rstrip('.') if abs(v)>.00001 else '0'
def point(x):return tuple(float(i) for i in x)
def cmd(k,*v):return '|'.join([k]+[num(x) if not isinstance(x,str) else x for x in v])
def fmt(a):return ' × '.join(num(x) for x in a)
class Sheet:
 def __init__(self,name,sz,den,topic='',idx=1):
  self.name=name;self.den=den;self.sz=sz; self.topic=topic
  self.w,self.h=w,h={1:(841,594),2:(594,420),3:(420,297)}[sz]
  self.views=[cmd('SHEET',sz,w,h,den)];self.notes=[];self.lines=[];self.rects=[];self.clashes=[]
  self.base=P('Process_Drafts' if topic else 'PDF')/(name if topic else name+'_VEC')
  self.cv=c=Canvas(str(self.base)+'.pdf',pagesize=(w*mm,h*mm),pageCompression=1)
  c.setTitle(name+' | P0 询价评审版');c.setAuthor('DSH · V8 / P0');c.scale(mm,mm)
  self.rect(12,7,w-19,h-14,.45)
  self.line(12,h-24,w-7,h-24,.35)
  self.txt(17,h-18,'V8  /  P0   REV 1    '+('工艺草稿' if topic else '核心零件')+'     '+str(idx).zfill(2),3.2,teal,b=True)
  self.txt(88,h-18,topic or bom[name]['D'],4.1,ink,b=True,limit=w-240)
  self.txt(w-12,h-18,'DRAFT / 询价评审版，待回签后方可下料',3.6,red,'r',True)
  self.line(12,56,w-7,56,.35)
  tx=w-194
  self.line(tx,7,tx,56,.35)
  for y in [20,31,44]:self.line(tx,y,w-7,y,.22)
  self.txt(tx+4,48,name,4,ink,b=True,limit=178)
  self.txt(tx+4,35,topic or bom[name]['D'],3.5,ink,b=True,limit=87)
  self.txt(tx+97,35,'A%d   /   1 : %d   /   mm   /   1 of 1'%(sz,den),3.3,dim)
  mat=('Q355B  /  焊后炉内去应力退火' if bom.get(name,{}).get('A')=='A' else 'Q355B  /  热处理状态待签')
  self.txt(tx+4,24,mat if not topic else '工艺示意   /   以签字版为准',2.85,ink)
  if not topic:self.txt(tx+107,24,'QTY  1    /    %.4f kg'%float(bom[name]['H']),3.0,ink)
  else:self.txt(tx+107,24,'TBD  /  未签核',3.0,red)
  self.txt(tx+4,12,'制图   DSH    /    复核 __________    批准 __________',2.65,muted)
  self.txt(tx+126,12,'第一角法',2.7,dim)
  x=w-35
  self.circ(x,13.4,4);self.circ(x,13.4,2);self.line(x-6,13.4,x+22,13.4,.16)
  self.line(x,8.6,x,18.2,.16);self.poly([(x+7,9.4),(x+19,11.4),(x+19,15.4),(x+7,17.4)],close=True)
  self.txt(17,48,'技术要求    /    GB/T 14692    ·    第一角投影',3.05,teal,b=True)
  items=['未注线性公差按 GB/T 1804-m，未注形位公差按 GB/T 1184-K。','焊件未注公差按 GB/T 19804-B。锐边倒钝去毛刺。','表面防锈、发黑及精加工贴合面遮蔽要求待回签。','本图基于导入实体生成，所有“待签”标注未经工程签字不得用于正式下料。']
  if name.startswith(('V8_01','V8_27','P0_ASM_03')):items[1]='CNC 加工，锐边倒钝去毛刺，孔口清理，避免磕碰。'
  for i,q in enumerate(items):self.txt(17,40-7*i,'%02d    '%(i+1)+q,2.85,ink,limit=tx-21)
  self.txt(17,11,'尺寸单位 mm   /   请勿量图取数   /   VEC 审图版   /   详见 P0_Feature_Check.csv',2.55,muted,sw=False)
  self.notes.append(cmd('T',17,11,2.45,'SW 原生视图  /  孔表及工艺详见配套 VEC 审图版  /  禁止量图取数'))
 def txt(self,x,y,s,h=3,c=ink,align='l',b=False,limit=0,sw=True,check=True):
  s=str(s);face='bd' if b else 'cn';w=fm.stringWidth(s,face,h)
  if limit and w>limit:h=h*limit/w;w=limit
  x-=w*{'l':0,'c':.5,'r':1}[align]
  if check:
   box=(x,y-.2*h,x+w,y+h*.92,s)
   for pre in self.rects:
    if min(pre[2],box[2])-max(pre[0],box[0])>.1 and min(pre[3],box[3])-max(pre[1],box[1])>.1:self.clashes.append((pre[-1],s))
   self.rects.append(box)
   if x<12 or x+w>self.w-7 or y<7 or y+h>self.h-7:self.clashes.append(('outside',s))
  self.cv.setFillColor(HexColor(c));self.cv.setFont(face,h);self.cv.drawString(x,y,s)
  if sw:self.notes.append(cmd('T',x,y,h*.76,s.replace('|','/')))
 def line(self,x,y,u,v,w=.27,c=ink,sw=True,dash=None):
  if math.hypot(u-x,v-y)<.0001:return
  cv=self.cv;cv.setLineWidth(w);cv.setStrokeColor(HexColor(c))
  if dash:cv.setDash(dash)
  cv.line(x,y,u,v)
  if dash:cv.setDash([])
  if sw:self.lines.append(cmd('L',x,y,u,v))
 def poly(self,pts,w=.28,c=ink,close=False,sw=True):
  for a,b in zip(pts,pts[1:]+([pts[0]] if close else [])):self.line(*a,*b,w,c,sw)
 def rect(self,x,y,w,h,l=.25,c=ink,sw=True):self.poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],l,c,True,sw)
 def circ(self,x,y,r,w=.3,c=ink,sw=True):
  self.cv.setLineWidth(w);self.cv.setStrokeColor(HexColor(c));self.cv.circle(x,y,r)
  if sw:self.lines.append(cmd('C',x,y,r))
 def arrow(self,x,y,dx,dy,sw=True):
  for k in [-.58,.58]:self.line(x,y,x+dx*2.7+k*dy,y+dy*2.7-k*dx,.18,dim,sw)
 def dh(self,x,u,y,at,s,sw=True):
  for a in [x,u]:self.line(a,y,a,at+math.copysign(2,at-y),.17,dim,sw)
  self.line(x,at,u,at,.18,dim,sw)
  self.arrow(x,at,1,0,sw);self.arrow(u,at,-1,0,sw)
  self.txt((x+u)/2,at+1.5,s,3.2,dim,'c',sw=sw)
 def dv(self,y,v,x,at,s,sw=True):
  for a in [y,v]:self.line(x,a,at+math.copysign(2,at-x),a,.17,dim,sw)
  self.line(at,y,at,v,.18,dim,sw)
  self.arrow(at,y,0,1,sw);self.arrow(at,v,0,-1,sw)
  self.txt(at-2,(y+v)/2-1.1,s,3.2,dim,'r',sw=sw)
 def title(self,x,y,w,s):
  self.line(x,y-2,x+w,y-2,.38,teal)
  self.txt(x,y,s,3.5,teal,b=True,limit=w)
 def para(self,x,y,w,arr,dy=7,h=3,sw=True):
  for i,s in enumerate(arr):self.txt(x,y-dy*i,s.lstrip('!'),h,red if s.startswith('!') else ink,limit=w,sw=sw)
 def finish(self):
  if self.clashes:print('OVERLAP',self.name,self.clashes[:10])
  self.cv.showPage();self.cv.save()
  if not self.topic:
   (A/(self.name+'.plan')).write_text('\n'.join(self.views+['S|']+self.lines+['N|']+self.notes),encoding='utf8')
  with fitz.open(str(self.base)+'.pdf') as d:
   d[0].get_pixmap(matrix=fitz.Matrix(1300/d[0].rect.width,1300/d[0].rect.width)).save(str(A/(self.name+'_check.png')))
   if '--png' in sys.argv:
    path=P('Process_Drafts' if self.topic else 'Preview_PNG')/(self.base.name+'.png')
    d[0].get_pixmap(dpi=210).save(str(path))
    for f in [path,self.base.with_suffix('.pdf')]:shutil.copyfile(f,P('To_Gemini_P0_Drawings')/f.name)

