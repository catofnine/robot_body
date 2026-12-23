from geometry import *
from sheet import *
# First angle: standard drawing view mapping in SolidWorks reference axes.
XY=np.array([[1.,0.,0.],[0.,1.,0.]])
XZ=np.array([[1.,0.,0.],[0.,0.,1.]])
YZ=np.array([[0.,1.,0.],[0.,0.,1.]])
iso=np.array([[1,1,0],[-1/np.sqrt(3),1/np.sqrt(3),2/np.sqrt(3)]])/np.sqrt(2)
views={'xy':(XY,'*前视',0),'xz':(XZ,'*下视',0),'left':(np.array([[0.,0.,1.],[0.,1.,0.]]),'*左视',0),'negYz':(YZ*[[ -1],[1]],'*左视',90),'yz':(YZ,'*右视',-90),'upper':(XZ*[[1],[-1]],'*上视',0),'iso':(iso,'*等轴测',0)}
def tx(edges,tr):
 R,t=tr
 def v(a):return np.asarray(a)@R+t
 return [('L',v(e[1]),v(e[2])) if e[0]=='L' else ('C',v(e[1]),v(e[2]),v(e[3]),e[4]@R,e[5],e[6],v(e[7])) for e in edges]
def view(S,edges,ori,x,y,den,center=None,sw=True,showholes=True,col=ink,lw=.37,hidden=False):
 mat,nm,ang=views[ori]
 if sw:S.views.append(cmd('V',nm,x,y,1/den,-120 if ori=='iso' and S.sz==1 else ang))
 if center is None:
  q=np.array([p for e in edges for p in e[1:3]])@mat.T
  center=(q.min(0)+q.max(0))/2
 def uv(p):return (mat@p-center)/den+[x,y]
 seen=set()
 cir=circles(edges)
 for e in edges:
  a,b=uv(e[1]),uv(e[2])
  if e[0]=='L':
   key=tuple(sorted([pt(a),pt(b)]))
   if key in seen:continue
   seen.add(key)
   S.line(*a,*b,lw,col,False)
   continue
  _,start,end,o,z,r,beta,mid=e
  axis=int(np.argmax(abs(z)));f=cir[axis,pt(o),round(r*2,4)]>6.282
  if f and not showholes:continue
  if f and ori=='iso':continue
  if f and abs(z@np.cross(*mat))<.1:continue
  p=uv(o);key=(pt(p),round(r,5))
  if f:
   if key in seen:continue
   seen.add(key)
   S.circ(*p,r/den,.27,col,False)
   if showholes is True:
    for j in np.eye(2):
     d=j*(r/den+1.1)
     S.line(*(p-d),*(p+d),.105,dim,False)
   continue
  if abs(z@np.cross(*mat))<.1:
   S.line(*a,*b,lw,col,False);continue
  # circular edges drawn as affine transforms of PDF circular arcs
  u=(start-o)/r;vv=np.cross(z,u)
  if np.dot(mid-o,vv)<0:vv=-vv
  t=mat@np.column_stack((u,vv));c=S.cv
  c.saveState();c.setStrokeColor(HexColor(col));c.setLineWidth(lw)
  c.transform(*t.T.ravel(),*p);c.arc(-r/den,-r/den,r/den,r/den,0,math.degrees(beta));c.restoreState()
 return uv
def table(S,x,y,widths,labels,rows,h=7.5,fs=2.85,native=False):
 w=sum(widths)
 for i,row in enumerate([labels]+rows):
  yy=y-(i+1)*h
  if i%2==0:
   S.cv.setFillColor(HexColor('#DFEDEC' if i==0 else '#F1F6F7'));S.cv.rect(x,yy,w,h,fill=1,stroke=0)
  S.line(x,yy,x+w,yy,.14,lt,native)
  off=x
  for m,s in zip(widths,row):
   S.txt(off+m/2,yy+(h-fs)/2+.32,s,fs,teal if not i else ink,'c',not i,m-1.45,native)
   off+=m
 for xx in np.cumsum([0]+widths):S.line(x+xx,y,x+xx,y-(1+len(rows))*h,.16,lt,native)
 S.line(x,y,x+w,y,.24,dim,native)
def hatch(S,x1,y1,x2,y2,step=3):
 for t in np.arange(0,x2-x1+y2-y1,step):
  S.line(x1+max(t-(y2-y1),0),y1+min(t,y2-y1),x1+min(t,x2-x1),y1+max(t-(x2-x1),0),.15,lt)
def slot(S,x,y):
 # enlarged process relief, intended geometry is explicitly marked as a sketch
 pts=[(x,y+24),(x,y-8),(x+8,y-8),(x+8,y),(x+48,y)]
 S.poly(pts,.52)
 S.line(x-14,y+24,x,y+24);S.line(x-14,y+24,x-14,y-18);S.line(x-14,y-18,x+48,y-18);S.line(x+48,y-18,x+48,y)
 hatch(S,x-14,y-18,x,y+24);hatch(S,x,y-18,x+48,y-8);hatch(S,x+8,y-8,x+48,y)
 S.dh(x,x+8,y-8,y-26,'1');S.dv(y-8,y,x+8,x+20,'1')
 S.txt(x+4,y+13,'B',3.4,teal,b=True);S.txt(x+28,y+5,'1 × 1',3.4,teal,b=True)

