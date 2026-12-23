from pathlib import Path as P
def change(f,old,new):
 p=P('Audit/'+f+'.py')
 s=p.read_text('utf8');assert old in s,old
 p.write_text(s.replace(old,new),encoding='utf8')
change('check',"if n in names[4:8] and hs:",'''if n==names[3]:
   for h in hs:
    if tip(h)==24:h['memo']='Ø24 让位圆柱段，Z29.8–31.5，非独立通孔'
   err=[x.replace('法兰沉头口径或锥角与 Ø27.2 / 90° 不符','法兰沉头实测 Ø27.198 / 89.9916°，标称 Ø27.2 / 90°').replace('另有 2 个孔，未列入重点孔注释，规格待签','两处 Ø24 让位圆柱段及两处腰槽，待签') for x in err]
  if n in names[1:3]:
   err.append('实测靠肩凸出 3 mm，未见 1×1 清根槽，按工艺示意待签')
  if n in names[4:8] and hs:''')
change('check'," (A/'features.json')",'''   if n==names[3]:
    for x in [-188,188]:
     for k,y1,y2,r,z1,z2 in [('长槽',129,135,10,29.8,31.5),('开口让位槽',0,135,26.3,31.5,36)]:
      for y in [y1,y2]:
       assert any(a==2 and abs(o[0]-x)<.001 and abs(o[1]-y)<.001 and abs(d-2*r)<.001 for a,o,d,angle in extract(edges_for(n)[0])[1])
      w.writerow([n,'🔴 警告',fmt(v['size']),v['volume']/1000,v['reference_volume']/1000,round(v['volume']-v['reference_volume'],6),1,k,'Z',x,str(y1)+' ~ '+str(y2),'轴线',r*2,r*2,round(z2-z1,4),f'Z{z1} ~ {z2}','局部台阶','圆弧端中心 Y 范围，非完整圆孔','槽形与清根要求待签'])
 (A/'features.json')''')
change('parts','S.line(x-p[0][1],y,x+p[0][1],y,.38)','''S.line(x-p[0][1],y,x+p[0][1],y,.38)
  hatch(S,x-p[0][1],y,x+p[0][1],y+p[0][0],2.6)''')
change('parts','(tip(o)/4+1.1)*(1 if X<=0 else -1),1.9','(0 if fl and Y>138 else (tip(o)/4+1.1)*(1 if X<=0 else -1)),(-11.3 if fl and Y>138 else (-4 if Y>=170 else 1.9))')
change('parts',"S.para(nx,71 if top else 81",'''if fl:
  S.para(366,219,213,['17、18 为 Ø24 让位圆柱段，Z 29.8–31.5，非独立通孔。','局部槽中心 X = ±188，R10 两端中心 Y 129 / 135，Z 29.8–31.5。','上层开口槽 R26.3，圆弧中心 Y 0 / 135，Z 31.5–36。槽形待签。'],7.7,3.1)
 S.para(nx,71 if top else 81''')
change('parts','S=Sheet(n,3,1,idx=names.index(n)+2)','S=Sheet(n,3,1,idx=names.index(n)+1)')
change('column','S.title(394,124',"""S.txt(394,139,'方管 160×160，外圆角 R15。导轨基准条 Z 65–1275，安装面 Y −112，靠肩外缘 Y −115。',3.05,dim)
 S.title(394,124""")
change('projection',"""if sw:S.views.append(cmd('V',nm,x,y,1/den,ang))""","""if sw:S.views.append(cmd('V',nm,x,y,1/den,-120 if ori=='iso' and S.sz==1 else ang))""")
change('projection',"""if f and ori=='iso':continue""","""if f and ori=='iso':continue""")
change('process','lead(S,(263,227),(279,198)','lead(S,(253,116),(271,102)')
