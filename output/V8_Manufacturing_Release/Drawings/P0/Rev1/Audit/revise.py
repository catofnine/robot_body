from pathlib import Path as P
def edit(n,*pairs):
 f=P('Audit/'+n+'.py');s=f.read_text('utf8')
 for a,b in pairs:
  assert a in s,a
  s=s.replace(a,b)
 f.write_text(s,'utf8')
edit('geometry',("A/(n+","P('../Audit')/(n+"))
edit('sheet',("'V8   /   P0      '","'V8  /  P0   REV 1    '"),("  for i,q in enumerate(items):","  if name.startswith(('V8_01','V8_27','P0_ASM_03')):items[1]='CNC 加工，锐边倒钝去毛刺，孔口清理，避免磕碰。'\n  for i,q in enumerate(items):"),("  self.txt(17,11,","  self.txt(17,11,"))
edit('column',("'本件孔位采用 SLDPRT 原点，轴向坐标由小至大列出。孔中心在与孔轴正交的两轴上定位。'","('左件 L  绕 Z 轴 −90°' if left else '右件 R  绕 Z 轴 +90°')+'，先旋转后平移。表中孔位均相对零件原点。'"),(" S.title(152,157", """ S.dv(y-hh,y-hh+45/4,x+uu,132,'45')
 S.txt(128,177,'Z 65',3,dim)
 S.txt(128,508,'Z 1275',3,dim)
 for z in (65,1275):
  yp=y+(z-670)/4
  S.line(x+73/4,yp,144,yp,.18,dim)
 S.title(152,157"""),("S.txt(394,139,", "S.txt(394,148,'管壁 10 mm   /   顶板厚 12 mm（Z 1308–1320）   /   05 孔 Ø8 实测深 10.1，平底剩厚 1.9。',3.25,dim)\n S.txt(394,139,"),(" S.finish()", """ S.txt(394,66,'05 孔 Ø8   /   按通孔或深 ≤ 8 mm 防钻尖穿底待签。当前模型未改。',3.65,red,b=True)
 S.finish()"""),("!'+s for s in g['warnings'][:1]","!'+s for s in g['warnings'][:1]"))
edit('parts',('idx=names.index(n)+1','idx=names.index(n)'),('所示轮廓未指定倒角，边缘倒钝，倒角值待签。','根部 10×10 避让为候选，现图仍保留直角，待签。'),("num(tip(h)))","num({'13':27.2,'27':18.2}.get(kind,tip(h))))"),("num(tip(o)) if tip(o)>diam(o)","('27.2' if fl else '18.2') if tip(o)>diam(o)"),("'Ø 沉头口'","'Ø 名义口径'"),("sample['memo'] if k!='01'","'实测 '+sample['memo'] if k!='01'"),
("nx=153 if top else 216","nx=153 if top else (321 if fl else 216)"),
("S.title(nx,107 if top else 132","S.title(nx,107 if top else 132"),
("S.para(nx,97 if top else 121,w-nx-14,notes,7.7,3.05)", """if top:
  notes[2]='8×Ø9 沉头齐平，名义 Ø18.2 / 90°。发黑防反光（DIC 光学基准面，待签）。'
  notes+=['01–08  Ø6.8 深 14，用途待确认。Ø8 H7 预钻 Ø7.7，以配铰图最终签核为准。','!连接螺钉 M8×30 → M8×35 为待核建议。下板厚 12，须先核实伸出及退刀空间。']
 elif fl:
  notes[0]='底面 A 平面度 0.03。4×Ø10 H7 预钻 Ø9.7，与 V8_01 合装配铰，以配铰图最终签核为准。'
  notes+=['!06/09、11/16 及四销孔有焊脚冲突。孔表为现状，严禁据此加工。']
 else:
  notes[1]='4×Ø10 H7 预钻 Ø9.7，与 V8_13 合装配铰，以配铰图最终签核为准。'
  notes+=['01–04  Ø5 深 10，疑配 V8_35 张紧挡块 4×M6。05–12  Ø6.8 深 14，疑配 V8_32 电机座 8×M8。','!用途待回签。M6 名义净边仅 2。通攻、加厚及后缘扩展方案未入模。']
 S.para(nx,97 if top else 121,w-nx-14,notes,7.2,3.05)"""),
(" S.para(nx,71 if top else 81,w-nx-14,['!'+s for s in g['warnings'][:2]],6.6,2.75)", """ if fl:
  S.title(174,132,130,'槽底轴剖   /   Y = 0    2 : 1')
  x=236;y=76
  for side in (-1,1):
   S.poly([(x,y),(x+side*65,y),(x+side*65,y+32),(x+side*52.6,y+32),(x+side*52.6,y+23),(x+side*24,y+23),(x+side*24,y+19.6),(x,y+19.6)],.36)
  hatch(S,x-65,y,x+65,y+19.6,4)
  S.line(x,y-4,x,y+35,.15,dim,False,[4,1,1,1])
  S.txt(174,121,'本件底面 Z0 = 总装 Z20。顶面 Z16，一级 Z11.5，二级 Z9.8。',2.85,dim)
  S.txt(193,109,'上层深 4.5',2.85,dim)
  S.txt(219,101,'下层再深 1.7',2.85,dim)
  S.dv(y,y+19.6,x-65,x-72,'9.8')
  S.txt(174,65,'剩厚 9.8    /    轴线 X = ±188，剖切取槽端中心。',2.9,dim)
  S.para(nx,78,w-nx-14,['!'+s for s in g['warnings'][:2]],6.6,2.85)"""))
edit('process',('!预留铰削余量、工艺顺序、内螺纹淬硬销长度 TBD / 待签。','Ø10 H7 预钻 Ø9.7，直径留量 0.3，以配铰图最终签核为准。','')[:2],('!销长、孔公差、配铰量及防过定位方案 TBD / 待签。','Ø8 H7 预钻 Ø7.7，直径留量 0.3，以配铰图最终签核为准。'),('未回签前不得将成品孔径直接作为合装前的加工尺寸。','!两组内螺纹淬硬销长度、工艺顺序及防过定位方案 TBD / 待签。'),('底孔实测值不代表已满足 H7。','销孔现位置与焊脚冲突，联动改位待签。'))

