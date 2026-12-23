from parts import *
def column(n,g,ed):
 left=n.endswith('L')
 S=Sheet(n,1,4,idx=1 if left else 2)
 x,y=89,353
 a,b,c=g['size'];uu=a/8;vv=b/8;hh=c/8
 uv=view(S,ed,'xz',x,y,4)
 lr=view(S,ed,'negYz',200,y,4)
 tp=view(S,ed,'xy',x,117,4)
 view(S,ed,'iso',315,345,4,sw=True)
 S.dh(x-uu,x+uu,y+hh,532,num(a));S.dv(y-hh,y+hh,x-uu,41,num(c))
 S.dh(200-vv,200+vv,y+hh,532,num(b))
 S.dv(117-vv,117+vv,x-uu,41,num(b))
 for xx,l in [(89,'主视  /  局部 X、Z'),(200,'左视  /  −Y、Z'),(315,'等轴测示意')]:
  S.txt(xx,548,l,3.4,teal,'c',True)
 S.txt(x,79,'俯视  /  X、Y',3.3,teal,'c')
 S.title(152,157,209,'基准 B  /  清根槽工艺示意   8 : 1')
 slot(S,181,117)
 S.para(238,137,122,['导轨基准面与靠肩交界。','1×1 清根，刀具及端部收尾待签。','!本示意为工艺要求，非实测槽形。','槽位置与长度按精铣图回签。'],9,3.05)
 R,t=map(np.array,g['pose']);d=np.array([0.,-1.,0.])@R
 S.title(394,553,425,('L  左件' if left else 'R  右件')+'     /     独立零件坐标与装配方向')
 S.para(394,542,420,['本件孔位采用 SLDPRT 原点，轴向坐标由小至大列出。孔中心在与孔轴正交的两轴上定位。','装配原点偏移  '+fmt(t)+' mm      导轨面外法向（总装 XYZ）   '+fmt(d)+'      单台 1 件。','同轴双侧孔按边界分段核对，表中 Ø 表示几何直径。螺纹规格、有效深度及配作要求待签。'],8,3.3)
 hs=g['holes']
 chunks=2 if len(hs)<101 else 3
 count=math.ceil(len(hs)/chunks);ww=414/chunks;hh1=min(8.8,371/(count+1))
 for j in range(chunks):
  rows=[]
  for h in hs[j*count:(j+1)*count]:
   i=h['axis'];fields=list(map(num,h['uv']));fields.insert(i,'—')
   rows.append([h['id'],'XYZ'[i],*fields,num(diam(h)),' / '.join(num(x) for x,y in h['profile'])])
  table(S,394+j*(ww+3),511,np.array([.08,.08,.12,.12,.13,.125,.345])*ww,['孔号','轴','X','Y','Z','Ø','轴向边界 mm'],rows,hh1,min(3.1,hh1*.52))
 groups=collections.defaultdict(list)
 for h in hs:
  I=h['axis'];xyz=list(h['uv']);xyz.insert(I,h['profile'][0][0])
  q,r=[lr,uv,tp][I](xyz);groups[(I,round(q,2),round(r,2))].append(h['id'])
 for (i,q,r),nu in groups.items():
  dx=3.2 if q>=[200,89,89][i] else -3.2
  tag(S,q,r,'/'.join(nu),dx,-.8)
 S.txt(394,139,'方管 160×160，外圆角 R15。导轨基准条 Z 65–1275，安装面 Y −112，靠肩外缘 Y −115。',3.05,dim)
 S.title(394,124,425,'焊后精铣与检测    /    组焊基准 A 为共用底法兰底面')
 S.para(394,112,423,['01    焊前基准面预留 2–3 mm 精铣余量，组焊后 550–600 ℃ 炉内去应力退火，保温曲线待签。','02    龙门精铣，基准 B（导轨安装面）对 A 垂直度 0.04，顶面对 A 平行度 0.04。','03    先复测方管与基准条方向，再交叉校核跨接孔、销孔及导轨孔。坐标轴为零件坐标，非总装坐标。','04    装夹、检测与清根槽对应 P0_ASM_02。工艺签字前禁止按名义轮廓下料。']+['!'+s for s in g['warnings'][:1]],9,3.45)
 S.finish()
if __name__=='__main__':
 data=json.loads((A/'features.json').read_text('utf8'))
 for n in names[1:3]:column(n,data[n],edges_for(n)[0])

