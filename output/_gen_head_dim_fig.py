# -*- coding: utf-8 -*-
"""光学模块一体化头部 —— 标注图：轴测 / 前视 / 侧视 / 明细表"""
import struct, math, os, sys
import xml.etree.ElementTree as ET
try: sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception: pass

OUT = r'E:\research\robot_body\output'
STL = os.path.join(OUT, 'optical_head_dic_d435i.stl')
A = []; R = []
def rect(x,y,w,h,fill,stroke,wid=1.4,rx=0):
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" stroke-width="%s"/>'%(x,y,w,h,rx,fill,stroke,wid))
def line(x1,y1,x2,y2,col='#111',wid=1.3,dash=None):
    d=' stroke-dasharray="%s"'%dash if dash else ''
    A.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>'%(x1,y1,x2,y2,col,wid,d))
def txt(x,y,s,fs=15,col='#111',anchor='start',bold=False):
    A.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="%d" fill="%s"%s>%s</text>'
             %(x,y,anchor,fs,col,' font-weight="bold"' if bold else '',s))
    w=sum(fs*(1.0 if ord(c)>0x2000 else 0.58) for c in s)
    x0=x if anchor=='start' else (x-w/2 if anchor=='middle' else x-w)
    R.append((s[:22],x0,y-fs*0.8,w,fs))
def arrow(x1,y1,x2,y2,col='#111',wid=1.2):
    line(x1,y1,x2,y2,col,wid)
    a=math.atan2(y2-y1,x2-x1)
    for s in (2.6,-2.6):
        A.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"/>'
                 %(x2,y2,x2-8*math.cos(a+s),y2-8*math.sin(a+s),col,wid))

def read_stl(p):
    size=os.path.getsize(p)
    with open(p,'rb') as f:
        f.seek(80); n=struct.unpack('<I',f.read(4))[0]
        if 84+n*50==size:
            d=f.read(n*50)
            return [struct.unpack_from('<12f',d,i*50)[3:12] for i in range(n)]
    return []

tris=read_stl(STL)
xs=[t[i] for t in tris for i in (0,3,6)]; ys=[t[i] for t in tris for i in (1,4,7)]; zs=[t[i] for t in tris for i in (2,5,8)]
CX=(min(xs)+max(xs))/2; CY=(min(ys)+max(ys))/2; CZ=(min(zs)+max(zs))/2
print('bbox X %.1f~%.1f  Y %.1f~%.1f  Z %.1f~%.1f'%(min(xs),max(xs),min(ys),max(ys),min(zs),max(zs)))

LX,LY,LZ=-0.35,0.45,0.82
def render(az,ax,ox,oy,scale,w,h):
    c1,s1=math.cos(math.radians(az)),math.sin(math.radians(az))
    c2,s2=math.cos(math.radians(ax)),math.sin(math.radians(ax))
    polys=[]
    for t in tris:
        pts=[]
        for i in (0,3,6):
            x=t[i]-CX; y=t[i+1]-CY; z=t[i+2]-CZ
            x1=x*c1-y*s1; y1=x*s1+y*c1
            pts.append((x1,y1*c2-z*s2,y1*s2+z*c2))
        ux,uy,uz=pts[1][0]-pts[0][0],pts[1][1]-pts[0][1],pts[1][2]-pts[0][2]
        vx,vy,vz=pts[2][0]-pts[0][0],pts[2][1]-pts[0][1],pts[2][2]-pts[0][2]
        nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
        l=math.sqrt(nx*nx+ny*ny+nz*nz)
        if l==0 or nz/l<-0.05: continue
        lam=(nx*LX+ny*LY+nz*LZ)/l
        if lam<0: lam=0
        polys.append(((pts[0][2]+pts[1][2]+pts[2][2])/3.0,pts,0.30+0.70*lam))
    polys.sort(key=lambda q:q[0])
    for _,pts,sh in polys:
        c=(158,172,190)
        col='#%02x%02x%02x'%(int(c[0]*sh),int(c[1]*sh),int(c[2]*sh))
        A.append('<polygon points="'+' '.join('%.1f,%.1f'%(ox+q[0]*scale,oy-q[1]*scale) for q in pts)
                 +'" fill="'+col+'" stroke="'+col+'" stroke-width="0.3"/>')
def proj(az,ax,x,y,z,ox,oy,scale):
    c1,s1=math.cos(math.radians(az)),math.sin(math.radians(az))
    c2,s2=math.cos(math.radians(ax)),math.sin(math.radians(ax))
    x-=CX; y-=CY; z-=CZ
    x1=x*c1-y*s1; y1=x*s1+y*c1
    return (ox+x1*scale, oy-(y1*c2-z*s2)*scale)

CW,CH=1640,1020
A.append('<text x="40" y="50" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="27" fill="#111">'
         '光学模块一体化头部（DIC + D435i）—— 三视图与明细</text>')
A.append('<text x="40" y="82" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="16" fill="#666">'
         '独立建模，不含立柱与龙门架　｜　单位 mm　｜　外形 185 × 200 × 130　｜　2026-10-28</text>')

# ---- A 轴测 ----
rect(40,100,520,470,'#fbfcfd','#333',1.8,rx=4)
txt(58,132,'A · 轴测（前上视角）',17,'#111',bold=True)
render(32,-30,300,430,2.35,0,0)
MARKS=[('1',-14.5,-180,40,'底板/前面板'),('2',0,-120,40,'DIC 镜头 Φ60'),
       ('3',-14.5,-190,30,'DIC 机身'),('4',80,-25,40,'D435i'),
       ('5',0,-8,75,'DIC 窗口 Φ38'),('6',80,-8,60,'D435i 窗口 142×128'),
       ('7',-20,-180,-20,'垫台 2 件')]
for lb,x,y,z,nm in MARKS:
    px,py=proj(32,-30,x,y,z,300,430,2.35)
    A.append('<circle cx="%.1f" cy="%.1f" r="12" fill="#1f6f66" stroke="#fff" stroke-width="1.6"/>'%(px,py))
    txt(px,py+5,lb,13,'#fff',anchor='middle')
    R.append(('mk'+lb,px,py,1,1))

# ---- B 前视 ----
rect(590,100,470,470,'#fbfcfd','#333',1.8,rx=4)
txt(608,132,'B · 前视（沿 -Y 看，光轴方向）',17,'#111',bold=True)
render(0,-90,825,400,2.5,0,0)
# 窗口标注
p1=proj(0,-90,0,0,40,825,400,2.5)
txt(p1[0]+30,p1[1]-14,'Φ38 窗口',14,'#c8641a')
line(p1[0]+8,p1[1]-8,p1[0]+28,p1[1]-12,'#c8641a',1.2)
p2=proj(0,-90,80,0,-24,825,400,2.5)
p3=proj(0,-90,80,0,85,825,400,2.5)
txt(p2[0]+82,p3[1]-8,'142×128 窗口',14,'#c03a2b')
txt(608,556,'两窗口均按视场锥开，远大于机身边缘',13,'#666')
txt(608,578,'两光轴等高 Z=40（垫台找平）',13,'#666')

# ---- C 侧视 ----
rect(1090,100,510,470,'#fbfcfd','#333',1.8,rx=4)
txt(1108,132,'C · 侧视（沿 +X 看，深度链）',17,'#111',bold=True)
render(90,-90,1290,400,2.3,0,0)
txt(1108,510,'深度链：前面板 8 + DIC 镜头 150',13,'#666')
txt(1108,532,'+ DIC 机身 42 = 200（总深）',13,'#666')
txt(1108,554,'D435i 深 25，前端与前面板齐平',13,'#666')

# ---- D 明细表 ----
rect(40,588,1560,300,'#fbfcfd','#333',1.6,rx=4)
txt(58,620,'D · 零件明细与关键尺寸',18,'#111',bold=True)
hdr=['编号','名称','尺寸 (mm)','位置','说明']
cw=[70,190,250,300,600]
for i,hh in enumerate(hdr):
    txt(58+sum(cw[:i]),656,hh,15,'#111',bold=True)
line(58,664,58+sum(cw),664,'#333',1.4)
rows=[
 ('1','底板 + 前面板','185×200×6 / 185×8×130','Y -200~0 / Y -8~0','底板承重，前面板开两窗'),
 ('2','DIC 镜头','Φ60 × 150','Y -158~-8','100mm 定焦，前端与前面板内表面齐平'),
 ('3','DIC 机身','29×42×29','Y -200~-158','Basler ace，置于镜头之后'),
 ('4','D435i 机身','90×25×25','Y -33~-8','前端与前面板内表面齐平'),
 ('5','DIC 窗口','Φ38 通孔','X=0, Z=40','视场锥 Φ31 + 20% 余量'),
 ('6','D435i 窗口','142×128 通孔','X 9~140, Z -24~85','87°×58° 视场锥外扩，防遮挡核心'),
 ('7','垫台 ×2','40×42×64.5 / 60×25×66.5','Z -39~25.5 / 27.5','把两相机光轴抬到同一高度 Z=40'),
]
for i,r in enumerate(rows):
    y=690+i*25
    for j,v in enumerate(r):
        txt(58+sum(cw[:j]),y,v,13,'#222')
txt(58,878,'体积 1,007,919 mm³（已核对：各件解析和 − 拼接重叠，无干涉）　｜　未建：定位销孔、安装法兰、高速相机总成',13,'#8a4510')

bad=[]
for i in range(len(R)):
    for j in range(i+1,len(R)):
        a,b=R[i],R[j]
        if not (a[1]+a[3]<b[1] or b[1]+b[3]<a[1] or a[2]+a[4]<b[2] or b[2]+b[4]<a[2]+a[4]):
            bad.append((a[0],b[0]))
outside=[nm for nm,x0,y0,w0,s in R if not (x0>=10 and x0+w0<=CW-10 and y0>=10 and y0+s<=CH-10)]
svg=('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
     '<rect width="100%%" height="100%%" fill="#fff"/>\n'
     '<rect x="12" y="12" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n%s\n</svg>\n'
     )%(CW,CH,CW,CH,CW-24,CH-24,'\n'.join(A))
p=os.path.join(OUT,'image_optical_head_dim.svg')
open(p,'wb').write(svg.encode('utf-8'))
ET.parse(p)
bb=open(p,'rb').read()
print('texts=%d overlaps=%d outside=%d'%(len(R),len(bad),len(outside)))
for x in bad[:6]: print('  overlap:',x)
for x in outside[:6]: print('  outside:',x)
print('KB=%.1f XML=OK'%(len(bb)/1024.0))
