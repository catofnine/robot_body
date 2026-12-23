# -*- coding: utf-8 -*-
"""单柱前 3 阶振型示意图：A 一阶弯曲剖面 / B 简并说明(俯视) / C 三阶轴压 / D 模态表"""
import numpy as np, math, os, sys
import xml.etree.ElementTree as ET
try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception:
    pass

# ================= 有限元（与报告一致）=================
E=70000.0; nu=0.33; G=E/(2*(1+nu)); rho=2.7e-9
b=150.0; t=5.0; L=1130.0
A=b*b-(b-2*t)**2
Iy=(b**4-(b-2*t)**4)/12.0
bm=b-t; Jt=4*(bm*bm)**2/(4*bm/t)
Mtip=40.0/1000.0
n=20; le=L/n

def k_local():
    k=np.zeros((12,12)); ea=E*A/le; gj=G*Jt/le
    k[0,0]=ea;k[6,6]=ea;k[0,6]=-ea;k[6,0]=-ea
    k[3,3]=gj;k[9,9]=gj;k[3,9]=-gj;k[9,3]=-gj
    c=E*Iy/le**3
    Kb=np.array([[12,6*le,-12,6*le],[6*le,4*le*le,-6*le,2*le*le],
                 [-12,-6*le,12,-6*le],[6*le,2*le*le,-6*le,4*le*le]])*c
    Kw=np.array([[12,-6*le,-12,-6*le],[-6*le,4*le*le,6*le,2*le*le],
                 [-12,6*le,12,6*le],[-6*le,2*le*le,6*le,4*le*le]])*c
    for idx,M in (([1,5,7,11],Kb),([2,4,8,10],Kw)):
        for i,ii in enumerate(idx):
            for j,jj in enumerate(idx): k[ii,jj]+=M[i,j]
    return k

def m_local():
    m=np.zeros((12,12)); mt=rho*A*le/2.0; jr=rho*2*Iy*le/2.0
    for i in (0,1,2,6,7,8): m[i,i]=mt
    for i in (3,4,5,9,10,11): m[i,i]=jr
    return m

R=np.array([[0.,1.,0.],[0.,0.,1.],[1.,0.,0.]])
T=np.zeros((12,12))
for i in range(4): T[3*i:3*i+3,3*i:3*i+3]=R
Kg=T@k_local()@T.T; Mg=T@m_local()@T.T
ndof=6*(n+1)
K=np.zeros((ndof,ndof)); M=np.zeros((ndof,ndof))
for e in range(n):
    i0=6*e; K[i0:i0+12,i0:i0+12]+=Kg; M[i0:i0+12,i0:i0+12]+=Mg
top=6*n
for d in (0,1,2): M[top+d,top+d]+=Mtip
free=list(range(6,ndof))
Kr=K[np.ix_(free,free)]; Mr=M[np.ix_(free,free)]
Dm=1.0/np.sqrt(np.diag(Mr))
Kt=(Kr*Dm[:,None])*Dm[None,:]
w2,V=np.linalg.eigh(Kt)
f=np.sqrt(np.clip(w2,0,None))/(2*np.pi)

def shape(m, comp):
    v=V[:,m]/Dm
    zs=[i*le for i in range(n+1)]
    vals=[v[6*i-6+comp] for i in range(n+1)]     # 节点 i 的全局分量
    mx=max(abs(x) for x in vals) or 1.0
    return zs,[x/mx for x in vals]

zs1,ux1=shape(0,0)     # 一阶 XZ 弯曲
_,uz3=shape(2,2)       # 三阶 轴向
f1,f2,f3=f[0],f[1],f[2]
rows=[(i+1,f[i]) for i in range(6)]

# ================= 画图 =================
A_=[]; R_=[]
def rect(x,y,w,h,fill,stroke,wid=1.4,rx=0,dash=None):
    d=' stroke-dasharray="%s"'%dash if dash else ''
    A_.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" stroke-width="%s"%s/>'
              %(x,y,w,h,rx,fill,stroke,wid,d))
def line(x1,y1,x2,y2,col='#111',wid=1.4,dash=None):
    d=' stroke-dasharray="%s"'%dash if dash else ''
    A_.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>'%(x1,y1,x2,y2,col,wid,d))
def poly(pts,fill,stroke,wid=1.4,dash=None,op=None):
    d=' stroke-dasharray="%s"'%dash if dash else ''
    o=' fill-opacity="%s"'%op if op else ''
    A_.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s"%s%s/>'
              %(' '.join('%.1f,%.1f'%p for p in pts),fill,stroke,wid,d,o))
def txt(x,y,s,fs=15,col='#111',anchor='start',bold=False):
    A_.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" '
              'font-size="%d" fill="%s"%s>%s</text>'%(x,y,anchor,fs,col,' font-weight="bold"' if bold else '',s))
    w=sum(fs*(1.0 if ord(c)>0x2000 else 0.58) for c in s)
    x0=x if anchor=='start' else (x-w/2 if anchor=='middle' else x-w)
    R_.append((s[:22],x0,y-fs*0.8,w,fs))

CW,CH=1500,1000
A_.append('<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="28" fill="#111">'
          '单柱前 3 阶振型 —— 150×150×5 铝方管 L=1130，顶端 40 kg</text>')
A_.append('<text x="40" y="86" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="17" fill="#666">'
          '自编 3D 梁单元有限元（20 单元）　振型按顶端位移归一化显示，非真实幅值　｜　2026-10-28</text>')

# ---- A 一阶弯曲（侧视）----
rect(40,120,390,620,'#fbfcfd','#333',1.8,rx=4)
txt(58,154,'A · 第 1 阶  一阶弯曲  29.83 Hz',18,'#111',bold=True)
AX0,AY0,SH=210,700,0.46
line(AX0,AY0,AX0,AY0-L*SH,'#c9ced6',1.4,'6 5')            # 未变形
p_up=[]; p_dn=[]
for i in range(n+1):
    x=AX0+ux1[i]*90.0; y=AY0-zs1[i]*SH
    p_up.append((x-14,y)); p_dn.append((x+14,y))
poly(p_up+p_dn[::-1],'#cfe0ea','#3d6b86',1.8,op='0.85')
txt(58,666,'虚线＝原轴线　实线＝变形后（放大显示）',14,'#666')
rect(AX0+ux1[n]*90.0-30,AY0-L*SH-56,60,50,'#f0d9b8','#b8874a',1.6)
txt(AX0+ux1[n]*90.0,AY0-L*SH-26,'40 kg',14,'#8a4510',anchor='middle')
line(AX0-70,AY0,AX0+70,AY0,'#c8641a',3)
txt(AX0,AY0+30,'底部全固定',14,'#c8641a',anchor='middle')
txt(58,690,'顶端侧移被放大显示（归一化=1）',14,'#666')
txt(58,714,'振型：悬臂一阶弯曲，顶端质量块主导',14,'#666')

# ---- B 简并说明（俯视）----
rect(450,120,300,620,'#fbfcfd','#333',1.8,rx=4)
txt(468,154,'B · 第 1、2 阶简并',18,'#111',bold=True)
BX,BY=600,420
rect(BX-70,BY-70,140,140,'#eef1f5','#7a8494',1.8)
txt(BX,BY+6,'截面',14,'#445',anchor='middle')
A_.append('<circle cx="%.1f" cy="%.1f" r="150" fill="none" stroke="#3d6b86" stroke-width="1.6" stroke-dasharray="7 5"/>'%(BX,BY))
for ang,col,lab in ((0,'#3d6b86','第1阶 XZ'),(90,'#2e7d32','第2阶 YZ')):
    a=math.radians(ang)
    ex=BX+150*math.cos(a); ey=BY-150*math.sin(a)
    line(BX,BY,ex,ey,col,4)
    A_.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>'
              %(ex,ey,ex-13*math.cos(a-0.4),ey+13*math.sin(a-0.4),ex-13*math.cos(a+0.4),ey+13*math.sin(a+0.4),col))
    txt(ex+(12 if ang==0 else 0),ey-(0 if ang==0 else 12),lab,14,col,anchor='start' if ang==0 else 'middle')
txt(468,600,'方形截面 → 两向弯曲刚度相同',14,'#666')
txt(468,624,'→ 第 1、2 阶同频 29.83 Hz',14,'#666')
txt(468,648,'两阶振型方向相互垂直',14,'#666')
txt(468,672,'报告时需说明"简并"',14,'#c8641a')

# ---- C 三阶轴向 ----
rect(790,120,240,620,'#fbfcfd','#333',1.8,rx=4)
txt(808,154,'C · 第 3 阶  轴向',18,'#111',bold=True)
CX0,CY0,CYH=910,700,0.46
line(CX0,CY0,CX0,CY0-L*CYH,'#c9ced6',1.4,'6 5')
v3=uz3[n]
rect(CX0-14,CY0-L*CYH,28,L*CYH,'#cfe0ea','#3d6b86',1.6)
topY=CY0-L*CYH*(1+v3*0.30) if v3>0 else CY0-L*CYH
rect(CX0-30,topY-50,60,50,'#f0d9b8','#b8874a',1.6)
line(CX0+40,topY-25,CX0+40,CY0-L*CYH+120,'#2e7d32',2.4)
A_.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#2e7d32"/>'
          %(CX0+40,CY0-L*CYH+112,CX0+34,CY0-L*CYH+126,CX0+46,CY0-L*CYH+126))
line(CX0-40,CY0-L*CYH+120,CX0-40,topY-30,'#c8641a',2.4)
A_.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#c8641a"/>'
          %(CX0-40,topY-38,CX0-46,topY-24,CX0-34,topY-24))
txt(808,600,'整体上下伸缩',14,'#666')
txt(808,624,'顶端 40 kg 与柱身',14,'#666')
txt(808,648,'一起轴向振动',14,'#666')
txt(808,672,'因质量块很重，',14,'#666')
txt(808,696,'该阶被压到 325 Hz',14,'#c8641a')

# ---- D 模态表 ----
rect(1050,120,410,620,'#fbfcfd','#333',1.8,rx=4)
txt(1068,154,'D · 前 6 阶频率',18,'#111',bold=True)
hdr=['阶','频率 Hz','振型','简并']
cw=[46,104,150,70]
x0=1068; yy=196
for i,h in enumerate(hdr):
    txt(x0+sum(cw[:i]),yy,h,15,'#111',bold=True)
line(x0,yy+8,x0+sum(cw),yy+8,'#333',1.4)
kinds=['弯曲 YZ','弯曲 XZ','轴向','弯曲 XZ','弯曲 YZ','扭转']
deg=['★','★','','★','★','']
for i in range(6):
    y=yy+36+i*40
    vals=[str(rows[i][0]),'%.2f'%rows[i][1],kinds[i],deg[i]]
    for j,v in enumerate(vals):
        txt(x0+sum(cw[:j]),y,v,15,'#222' if i>=2 else '#c8641a')
txt(1068,500,'★ = 成对简并（同频不同向）',14,'#c8641a')
txt(1068,540,'独立频率只有 4 个：',14,'#222')
txt(1068,566,'29.83 / 325.33 / 568.72 /',14,'#222')
txt(1068,592,'597.65 Hz',14,'#222')
txt(1068,640,'一阶 29.8 Hz 由 40 kg',14,'#222')
txt(1068,666,'顶端质量主导；立柱',14,'#222')
txt(1068,692,'自重仅 8.85 kg',14,'#222')

bad=[]
for i in range(len(R_)):
    for j in range(i+1,len(R_)):
        a,c=R_[i],R_[j]
        if not (a[1]+a[3]<c[1] or c[1]+c[3]<a[1] or a[2]+a[4]<c[2] or c[2]+c[4]<a[2]+a[4]):
            bad.append((a[0],c[0]))
svg=('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
     '<rect width="100%%" height="100%%" fill="#ffffff"/>\n'
     '<rect x="14" y="14" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n%s\n</svg>\n'
     )%(CW,CH,CW,CH,CW-28,CH-28,'\n'.join(A_))
p=r'E:\research\robot_body\output\image_mode_shapes.svg'
open(p,'wb').write(svg.encode('utf-8'))
ET.parse(p)
bb=open(p,'rb').read()
print('texts=%d overlaps=%d'%(len(R_),len(bad)))
for x in bad[:8]: print('  overlap:',x)
print('f1..f6:',[round(rows[i][1],2) for i in range(6)])
print('KB=%.1f XML=OK BOM=%s'%(len(bb)/1024.0, bb[:3]==b'\xef\xbb\xbf'))
