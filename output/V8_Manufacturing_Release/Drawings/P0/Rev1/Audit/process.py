from parts import *
pn=['P0_ASM_01_FourGusset_Weldment_DRAFT','P0_ASM_02_Datum_CMM_Inspection_DRAFT','P0_ASM_03_Match_Reaming_DRAFT']
ptitles=['双柱四筋组焊与精铣留量','组焊基准与三坐标检测','合装配铰与定位销']
def draft(i,den):
 return Sheet(pn[i],2,den,ptitles[i],i+1)
def lead(S,pt,xy,s):
 S.line(*pt,*xy,.22,teal);S.circ(*pt,1.2,.38,teal)
 S.txt(*xy,s,3.1,teal,'l' if xy[0]>=pt[0] else 'r',True)
def drafts():
 g=json.loads((A/'features.json').read_text('utf8'))
 poses=pose()
 ed={n:tx(edges_for(n)[0],poses[n]) for n in names}
 S=draft(0,5)
 for j,orient in enumerate(['xz','yz','iso']):
  x=[94,231,355][j];y=227
  center=views[orient][0]@np.array([0,0,670])
  for k,n in enumerate(names[1:8]):
   view(S,ed[n],orient,x,y,5,center,False,False,[ink,ink,dim,teal,teal,teal,teal][k],.32)
  S.txt(x,377,['双柱正面    /    −Y 侧','右侧方位示意    /    +X 侧','组焊轴测    /    七件'][j],3.15,teal,'c',True)
 S.dh(62,126,357,366,'320')
 S.dv(97,357,62,41,'1300')
 lead(S,(94,97),(127,74),'A  法兰底面')
 lead(S,(62,256),(38,231),'B')
 lead(S,(253,116),(271,102),'后筋方向')
 S.title(426,373,145,'01    组焊零件范围')
 S.para(426,359,145,[str(i+1).zfill(2)+'   '+n for i,n in enumerate(names[1:8])],9,3)
 S.title(426,286,145,'02    加工余量示意')
 S.rect(438,251,116,13,.38)
 S.line(438,271,554,271,.36,red,False,[4,2])
 S.dv(264,271,438,431,'')
 S.txt(449,275,'毛面  +2 ~ 3 mm',3,red)
 S.txt(445,255,'成品面  A / B / 顶面',3.2)
 S.para(426,238,145,['以上留量示意不按比例。','采用签核总装中有效实例位姿。','仅显示 A 组七件，透明线框用于识别位置。','四块筋板不得按正投影重合数合并。'],8)
 S.title(426,190,145,'03    TBD  /  待签')
 S.para(426,177,145,['焊前预留 2–3 mm，精铣后验收。','焊序、坡口、焊脚与变形控制待签。','550–600 ℃ 去应力退火，保温、升降温','曲线及无损探伤标准待签。','!禁作焊接工艺规程或下料图。'],9)
 S.txt(231,63,'Dual_Column_BackToBack_V8_4Gusset.SLDASM    /    总装坐标 mm    /    两柱间拼接面 X = 0',2.8,muted,'c')
 S.finish()
 S=draft(1,5)
 for j,orient in enumerate(['xz','xy']):
  x,y=(98,224) if not j else (269,314)
  den=5 if not j else 2
  center=views[orient][0]@np.array([0,0,670])
  for n in names[1:(3 if j else 8)]:view(S,ed[n],orient,x,y,den,center,False,False,ink,.28)
  S.txt(x,380,['主视    /    基准方向','柱顶局部俯视    /    采点带  1 : 2'][j],3.4,teal,'c',True)
 for y in [130,180,230,280,330]:
  for x in [59,137]:S.circ(x,y,1.6,.55,teal)
 for x in (76,89,108,122):S.circ(x,354,1.4,.48,red)
 for x in (57,80,116,139):S.circ(x,94,1.45,.48,dim)
 lead(S,(80,94),(114,73),'A  底面')
 lead(S,(59,180),(40,194),'B')
 lead(S,(122,354),(138,368),'顶面')
 for x in [194,205,233,305,333,344]:
  for y in (276,350):S.circ(x,y,1.6,.4,red)
 S.txt(269,219,'红圈为顶面采点分区示意，避孔、焊趾及边缘',3.05,red,'c')
 S.title(174,194,188,'B 面靠肩    /    清根位置示意   8 : 1')
 slot(S,208,138);S.para(268,150,91,['导轨面 B 沿高度分层采点。','1×1 清根槽不参与基准拟合。','实际刀路及清根长度待签。'],10,2.88)
 S.title(382,375,191,'组焊后龙门精铣    /    检验限值 mm')
 table(S,382,361,[55,60,36,38],['面','项目','基准','限值'],[['底法兰底面','平面度','—','0.03'],['导轨面 B','垂直度','A','0.04'],['立柱顶面','平行度','A','0.04']],11,3.05)
 S.para(382,290,191,['01   法兰底面覆盖全域，避开孔口及局部缺口。','02   左右导轨安装面按高、中、低分层，扫查全长。','03   分别覆盖两柱顶端，复核装配后光学桥板。','04   采用三坐标或激光跟踪仪，保留原始点云和拟合记录。','05   图中标记仅表达采点区域，非精确探针坐标。'],11,3.1)
 S.title(382,211,191,'TBD  /  检验方案待签')
 S.para(382,195,191,['支承状态、温度补偿、基准建立方法与测量不确定度待签。','采点密度、异常点规则、判定方法和最终报告格式待签。','!示意阈值来自 P0 任务书，未作实物检验。'],11,3.1)
 S.finish()
 S=draft(2,2)
 for j,n in enumerate([names[3],names[-1]]):
  x,y=168,[291,127][j]
  uv=view(S,ed[n],'xy',x,y,2,sw=False)
  pins=[h for h in g[n]['holes'] if '配铰' in h.get('memo','')]
  ident='AB' if not j else 'T'
  other=names[0] if not j else None
  rows=[]
  for i,h in enumerate(pins):
   v=np.array([*h['uv'],h['profile'][0][0]])@poses[n][0]+poses[n][1]
   q,r=uv(v)
   S.circ(q,r,5.4,.47,red)
   S.txt(q+6,r+3,ident+str(i+1),2.6,red,b=True)
   rows.append([ident+str(i+1),num(v[0]),num(v[1]),'Ø10 H7' if not j else 'Ø8 H7'])
  S.txt(x,y+[91,58][j],['V8_13 与 V8_01   /   合装配铰','V8_27 与立柱顶盖   /   配合待签'][j],3.65,teal,'c',True)
  ht=[376,200][j]
  S.title(327,ht,247,['01   共用底法兰及底座    /    4×Ø10 H7','02   顶部光学桥板    /    2×Ø8 H7'][j])
  table(S,327,ht-12,[46,58,58,79],['编号','总装 X','总装 Y','配合意图'],rows,10,3.2)
  S.para(327,ht-[79,59][j],245,(['以基准 A 支承定位，合装夹紧后复测孔位。','配对编号，记录拆装方向。销孔现位置与焊脚冲突，联动改位待签。','Ø10 H7 预钻 Ø9.7，直径留量 0.3，以配铰图最终签核为准。'] if not j else ['核实两柱顶盖配合深度、销孔间距与装拆方向。','Ø8 H7 预钻 Ø7.7，直径留量 0.3，以配铰图最终签核为准。','!两组内螺纹淬硬销长度、工艺顺序及防过定位方案 TBD / 待签。']),10,3.18)
 S.finish()
if __name__=='__main__':drafts()


