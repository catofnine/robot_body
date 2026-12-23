from projection import *
from check import diam,tip,length,holetext
def detail(S,h,x,y,sc,thick,bottom,kind):
 p=[((a-bottom)*sc,d*sc/2) for a,d in h['profile']]
 r=max(j for i,j in p)+8;top=thick*sc
 for sign in (-1,1):
  path=[(x+sign*j,y+i) for i,j in p]
  S.poly([(x+sign*r,y),(x+sign*r,y+top),(path[-1][0],y+top)]+path[::-1]+[(path[0][0],y),(x+sign*r,y)],.36)
  hatch(S,min(x+sign*(r-8),x+sign*r),y,max(x+sign*(r-8),x+sign*r),y+top,2.6)
 if p[0][0]>.0001:
  S.line(x-p[0][1],y+p[0][0],x+p[0][1],y+p[0][0],.4)
  S.line(x-p[0][1],y,x+p[0][1],y,.38)
  hatch(S,x-p[0][1],y,x+p[0][1],y+p[0][0],2.6)
 S.line(x,y-4,x,y+top+6,.14,dim,False,[4,1,1,1])
 S.dh(x-p[-1][1],x+p[-1][1],y+top,y+top+7,'Ø'+num({'13':27.2,'27':18.2}.get(kind,tip(h))))
 S.dv(y+p[0][0],y+top,x-r,x-r-7,num(length(h)))
 if kind!='01':S.dh(x-p[0][1],x+p[0][1],y,y-7,'Ø'+num(diam(h)))
def gusset(n,g,ed):
 S=Sheet(n,3,1,idx=names.index(n))
 a,b,t=g['size']
 view(S,ed,'yz',95,169,1);view(S,ed,'xz',179,169,1)
 S.dh(95-b/2,95+b/2,169-t/2,84,num(b));S.dv(169-t/2,169+t/2,95-b/2,49,num(t));S.dh(179-a/2,179+a/2,169-t/2,84,num(a))
 S.txt(95,254,'主视  /  Y–Z',3.2,teal,'c',True);S.txt(179,254,'左视  /  X–Z',3.2,teal,'c',True)
 view(S,ed,'iso',304,203,1.4,sw=True,lw=.33)
 S.txt(304,144,'轴测示意  /  非主比例',2.7,muted,'c')
 S.title(221,129,178,'焊接轮廓    /    '+n.rsplit('_',1)[-1])
 S.para(221,118,177,['三角形直边尺寸以本件投影为准，图示厚度 '+num(a)+' mm。','根部 10×10 避让为候选，现图仍保留直角，待签。','!焊脚尺寸及坡口待组焊总图签核。','组焊后随柱体去应力，检验基准及焊序待签。','装配坐标范围（mm）'],7.8,3.15)
 S.txt(221,76,'    '.join(k+'  '+num(i)+' ~ '+num(j) for k,i,j in zip('XYZ',g['min'],g['max'])),3.15,dim)
 S.finish()
def tag(S,x,y,s,dx=4,dy=3):
 S.txt(x+dx,y+dy,s,2.38,teal,'l' if dx>0 else 'r',True,sw=False)
def plate(n,g,ed):
 k=n[3:5];top=k=='27';fl=k=='13';sz=3 if top else 2
 S=Sheet(n,sz,2,idx={'01':8,'13':3,'27':9}[k])
 w,h=S.w,S.h;xx,yy,zz=g['size'];u=xx/4;v=yy/4
 x,y=(131,196) if top else (181,268)
 uv=view(S,ed,'xy',x,y,2)
 S.dh(x-u,x+u,y+v,y+v+11,num(xx));S.dv(y-v,y+v,x-u,x-u-12,num(yy))
 side=x+u+24;bt=y-v-23
 view(S,ed,'left',side,y,2)
 view(S,ed,'upper',x,bt,2)
 S.dh(side-zz/4,side+zz/4,y-v,y-v-9,num(zz))
 S.txt(x,bt-14,'X–Y 平面图   /   原点为板中心，+X 向右，+Y 向上',2.72,dim,'c')
 hs=g['holes']
 for o in hs:
  if o['axis']==2:
   X,Y=o['uv'];q,r=uv([X,Y,0]);tag(S,q,r,o['id'],(0 if fl and Y>138 else (tip(o)/4+1.1)*(1 if X<=0 else -1)),(-11.3 if fl and Y>138 else (-4 if Y>=170 else 1.9)))
  else:print('NON-Z',o)
 loc=260 if top else 366
 S.title(loc,h-36,w-loc-12,'孔位索引    /    X、Y 绝对坐标    mm')
 widths=[13,21,21,25,23,33] if top else [19,31,31,36,34,55]
 rows=[[o['id'],*map(num,o['uv']),num(diam(o)),num(length(o)),('27.2' if fl else '18.2') if tip(o)>diam(o) else '—'] for o in hs]
 rh=min(7.65,(h-151)/max(1,len(rows)+1))
 table(S,loc,h-41,widths,['孔号','X','Y','Ø 底孔','深度','Ø 名义口径'],rows,rh,min(rh*.52,2.9),native=False)
 g1=[o for o in hs if ('沉头' in o.get('memo','') or 'M12' in o.get('memo',''))]
 if g1:
  sample=g1[0]; sx,sy,sc=(64,73,1.5) if top else (77,84,2)
  detail(S,sample,sx,sy,sc,zz,g['min'][2],k)
  S.txt(sx+max(30,tip(sample)*sc/2+14),sy+sc*zz*.62,'孔 '+sample['id']+'  轴剖  '+num(sc)+' : 1',2.9,teal,b=True)
  S.txt(sx+max(30,tip(sample)*sc/2+14),sy+sc*zz*.62-8,'实测 '+sample['memo'] if k!='01' else '实测剩厚 '+num(zz-length(sample))+' mm',2.8,dim)
 if k=='01':
  notes=['上、下大面平面度 0.03，平行度 0.03。','4×Ø10 H7 与 V8_13 合装配铰，铰量待签。','12×M12 标称深 16。实测底孔见坐标表，深度自顶面计。','!螺纹有效牙深、底厚及对应螺栓长度待回签核定。']
 elif fl:
  notes=['底面基准 A，平面度 0.03。4×Ø10 H7 与 V8_01 合装配铰，余量待签。','12×Ø13.5 沉头。维持现有 ISO 10642 90° 沉头 Ø27.2 方案待核。','!暂不改 M12 平底沉孔。沉头贴合与剩余承压截面须复核。','焊后 550–600 ℃ 去应力，基准留量 2–3 mm。']
 else:notes=['上面平面度 0.02，上下平行度 0.02，Ra 1.6。','装配后顶面对 A 平行度 0.04。2×Ø8 H7 配铰待签。','8×Ø9 沉头齐平。发黑防反光（DIC 光学基准面，待签）。']
 nx=153 if top else (321 if fl else 216)
 S.title(nx,107 if top else 132,w-nx-14,'精加工与复验    /    待签')
 if top:
  notes[2]='8×Ø9 沉头齐平，名义 Ø18.2 / 90°。发黑防反光（DIC 光学基准面，待签）。'
  notes+=['01–08  Ø6.8 深 14，用途待确认。Ø8 H7 预钻 Ø7.7，以配铰图最终签核为准。','!连接螺钉 M8×30 → M8×35 为待核建议。下板厚 12，须先核实伸出及退刀空间。']
 elif fl:
  notes[0]='底面 A 平面度 0.03。4×Ø10 H7 预钻 Ø9.7，与 V8_01 合装配铰，以配铰图最终签核为准。'
  notes+=['!06/09、11/16 及四销孔有焊脚冲突。孔表为现状，严禁据此加工。']
 else:
  notes[1]='4×Ø10 H7 预钻 Ø9.7，与 V8_13 合装配铰，以配铰图最终签核为准。'
  notes+=['01–04  Ø5 深 10，疑配 V8_35 张紧挡块 4×M6。05–12  Ø6.8 深 14，疑配 V8_32 电机座 8×M8。','!用途待回签。M6 名义净边仅 2。通攻、加厚及后缘扩展方案未入模。']
 S.para(nx,97 if top else 121,w-nx-14,notes,7.2,3.05)
 if fl:
  S.para(366,219,213,['17、18 为 Ø24 让位圆柱段，Z 29.8–31.5，非独立通孔。','局部槽中心 X = ±188，R10 两端中心 Y 129 / 135，Z 29.8–31.5。','上层开口槽 R26.3，圆弧中心 Y 0 / 135，Z 31.5–36。槽形待签。'],7.7,3.1)
 if fl:
  S.title(174,132,130,'槽底轴剖   /   Y = 0    2 : 1')
  x=236;y=76
  for side in (-1,1):
   S.poly([(x,y),(x+side*54.6,y),(x+side*54.6,y+32),(x+side*52.6,y+32),(x+side*52.6,y+23),(x+side*24,y+23),(x+side*24,y+19.6),(x,y+19.6)],.36)
  hatch(S,x-54.6,y,x+54.6,y+19.6,4)
  S.line(x,y-4,x,y+35,.15,dim,False,[4,1,1,1])
  S.txt(174,121,'本件底面 Z0 = 总装 Z20。顶面 Z16，一级 Z11.5，二级 Z9.8。',2.85,dim)
  S.txt(193,109,'上层深 4.5',2.85,dim)
  S.txt(212,101,'下层再深 1.7',2.85,dim)
  S.dv(y,y+19.6,x-54.6,x-64,'9.8')
  S.txt(174,65,'剩厚 9.8    /    轴线 X = ±188，局部截取，外侧轮廓省略。',2.9,dim)
  S.para(nx,78,w-nx-14,['!'+s for s in g['warnings'][:2]],6.6,2.85)
 S.finish()
if __name__=='__main__':
 data=json.loads((A/'features.json').read_text('utf8'))
 for n,g in data.items():
  ed,v=edges_for(n)
  if n[3:5]=='15':gusset(n,g,ed)
  elif n[3:5]!='02':plate(n,g,ed)


