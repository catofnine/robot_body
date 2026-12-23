from stage import *
import runpy
a=P('Audit')
inv=json.loads(P('inventory.json').read_text())
d=json.loads(P('measure.json').read_text())
drop={'V8_15_Outer_Gusset_SideL','V8_15_Outer_Gusset_SideR'}
revised=[]
for k,n,g,path in inv:
 if k in drop:continue
 if g:
  f=P(path);target=P('STEP_2')/f.parent.name/f.name
  target.parent.mkdir(parents=True,exist_ok=True)
  if not target.exists():shutil.copyfile(f,target)
  assert sha(target)==sha(f)
  path=str(target)
 revised.append([k,n,g,path])
assert len(revised)==60 and sum(item[1] for item in revised)==81
assert len(list(P('STEP_2').rglob('*.step')))==31
(a/'inventory_2.json').write_text(json.dumps(revised,indent=1))
s=P('bom.py').read_text(encoding='utf8').replace("load('inventory.json')","load('Audit/inventory_2.json')").replace('len(made)==len(d)','len(made)==31').replace('Audit/post','Audit/rev2_post').replace("load('before.json')","load('Audit/rev2_pre.json')").replace('V8_Manufacturing_BOM.xlsx','V8_Manufacturing_BOM_2.xlsx')
s=s.replace('V8   /','V8 R2   /').replace('M12 有效深16','M12 底孔深16，核实有效牙深').replace('① 台达 RS1 无抱闸，须改选带抱闸型号。 ② Zimmer MKS2001A 须获官方动态防坠确认或升级型号。','SS1 尾号及回路待签，抱闸仅停稳保持。MKS2001A 二次锁紧，动态防坠须确认或升级。').replace('RS1 无抱闸，选型待签','核对台达原样本尾号、加长后机身长及含轴总长、90° 插头及弯曲半径；不得用于动态停车')
s=s.replace("  if 'Arrestor' in code:state='静态夹持候选，动态防坠能力未确认'","""  if 'Servo' in code:
   model='ECM-B3M-C20807SS1（候选）'
   detail='台达 750 W，24 VDC 失电抱闸，主保持。原 RS1 取消采购。机身 183.3–193.3 mm 仅作假设包络'
  if 'Arrestor' in code:state='仅二次锁紧。动态防坠须厂家针对所用导轨和工况书面确认，否则升级；禁止按静态夹持力验收。'""")
s=s.replace(" if code in ('底座法兰','正背跨板') and '10642' in model:state+=", """ if code=='电控':
  detail='配独立 24 VDC 抱闸电源及继电器回路，核对线圈电流、浪涌保护和释放时序'
  state='伺服受控减速至停稳再抱闸。驱动器、制动控制及失电安全回路待签'
 if code in ('底座法兰','正背跨板') and '10642' in model:state+=""")
s=s.replace(" row(p,[p.max_row-2,cat", """ if code=='底座法兰' and '10642' in model:state='现版 ISO 10642。DIN 912 M12 试算剩厚仅3，暂不采用。禁止沿用原长度。'
 if code=='正背跨板' and '10642' in model:state='仅正面24颗评估 DIN 912 M8 10.9/12.9，沉孔 Ø15 深9，余7。背面16颗保持原方案。'
 row(p,[p.max_row-2,cat""")
s=s.replace("p.auto_filter.ref=", """row(p,[p.max_row-2,'补充采购','两轴抱闸回路','抱闸继电器及保护','24 VDC，选型待确认','待定',2,'每轴一路，按通道估算','与驱动器配套核对，不重复采购。'],'FFF0D5')
p.auto_filter.ref=""")
s=s.replace("for x in ['历史基线", """for x in ['方案 A 已取消两侧筋。原总装仍为 83 实例，修订版预计 81 实例。原生四态检查待执行。','历史基线""")
s=s.replace(" remark='右筋底部悬空，停发复核' if 'SideR' in k else '核对剩余焊脚' if 'SideL' in k else "," remark=")
s=s.replace(" v3=d[k]", """ if id=='17':tol+='；90° 油嘴及延长软管'
 if id=='12':tol+='；优先预装臂座再装承载板'
 if id=='13':tol+='；暂不改 M12 平底沉孔'
 if id=='25':tol+='；新制件试算 M8 平底沉孔 Ø15 深9，待签'
 v3=d[k]""").replace('bg,h=54','bg,h=70')
(a/'bom_2_source.py').write_text(s,encoding='utf8')
z=runpy.run_path(str(a/'bom_2_source.py'))
total=z['total'];summary=z['summary'];md=z['md']
assert len(md)==31 and sum(x.startswith('| P0') for x in md)==9
assert abs(total+sum(d[k]['volume_mm3']*7.85e-6 for k in drop)-268.04388124)<1e-6
for sh in z['c'].worksheets:
 assert not any(cell.data_type=='e' for rr in sh for cell in rr)
for i in range(4,35):assert P(z['c'].worksheets[0][f'L{i}'].hyperlink.target).exists()
for g,(num,n,kg) in summary.items():print(g,num,n,round(kg,4))
print('自制件 35 件',round(total,4),'kg')
tables='\n'.join(f'|{g}|{t}|{n}|{m:.4f}|' for g,(t,n,m) in summary.items())
doc=f"""# V8 制造修订 2｜仅限框架询价，严禁下料

本轮采用方案 A。A 组保留两根立柱、一块共用底法兰及前后四块落地筋。左右侧筋从清单及 STEP_2 同时取消，关闭右侧筋悬空项。原版 STEP 只作追溯，不得混发。须重新核定四筋焊缝、根部刚度和稳定性，旧六筋仿真不能直接沿用。

|工艺组|图号|单台件数|净重 kg|
|---|---:|---:|---:|
{tables}
|合计|31|35|{total:.4f}|

按原几何密度计算，减少 {(268.04388124-total):.4f} kg。含旧护罩包络，不含焊材、余量、外购件或拟改孔的重量差。原始装配 83 实例、62 种；修订有效 81 实例、60 种；Travel 解锁时再少一销。原生签核待执行。仅可将 STEP_2 中的 A 组用于框架询价。

## 工艺与 P0 总图

Q355B 基准面焊前留 2–3 mm，焊后 550–600 ℃ 炉内去应力退火，再龙门精铣。底面 A 平面度 0.03 mm，导轨面 B 对 A 垂直度 0.04 mm，清根槽 1×1 mm，顶面对 A 平行度 0.04 mm。焊序、焊脚、热处理曲线和检测方案待签。承载板、接口板 7075-T6；背架 6061-T6 黑色阳极氧化；滑槽 6061-T651 对称粗精铣。

1. 四筋双柱组焊总图，标明精铣余量及受力焊缝
2. 装配基准与三坐标检验图
3. 合装销孔配铰图
4. 1.5 mm 护罩折弯展开图与固定方案
5. 最终紧固件明细表，含强度等级、头型、有效啮合及拧紧要求

## 驱动和维护

- 两轴均按台达 750 W、独立 24 VDC 失电抱闸采购要求。候选 ECM-B3M-C20807SS1，取消 RS1 采购。[分销商规格](https://www.digikey.com/en/products/detail/delta-electronics-industrial-automation/ECM-B3M-C20807SS1/21778343)列明带抱闸、80 mm 机座、35 mm 轴伸。订货前回签台达正式图、尾号、线圈电流、机身及含轴总长、90° 插头及线缆弯曲半径。原机身 148.3 mm 加长 35–45 mm 时，假设机身 183.3–193.3 mm，含轴 218.3–228.3 mm，尾面 Z248.3–258.3，仅为占位。侧间隙最不利约 6 mm。未换入真实电机模型。
- 伺服驱动受控制动，停稳后电机抱闸承担主保持，Zimmer MKS2001A 二次锁紧。抱闸配独立 24 VDC 电源和继电器回路，核对时序和浪涌抑制。失电、超速及传动失效的动态防坠须另行确认。索取 Zimmer 工况书面认可或升级型号。参见[台达抱闸使用限制](https://filecenter.deltaww.com/Products/download/06/060201/Manual/DELTA_IA-ASD_ASDA-B3_UM_EN_20250108.pdf#page=50)、[接线说明](https://filecenter.deltaww.com/Products/download/06/060201/Manual/DELTA_IA-ASD_ASDA-B3_UM_EN_20230428.pdf#page=76)与[Zimmer 夹持功能资料](https://www.zimmer-group.com/swk-datasheet/PMI-SME-20-SMESB-MKS2001A-EN.pdf)。
- V8_17 优先采用 90° 弯头油嘴加延长软管引至可维护侧，检查全行程防夹、防磨及弯曲半径。备选在 V8_06 开注油工艺孔，先复核强度及孔系，未改模型。
- V8_12 优先先用 5×M5 将接口板锁至 xArm 6 底座，再整体装上 V8_06。先试装确认 8 个连接螺钉和两定位销仍可接近。球头内六角可辅助引入，最终紧固按厂家要求使用可控扭矩工具。须用真实工具验证。

## 紧固件与下料条件

V8_13 暂保留现有沉头方案，M12 全埋平底沉孔仅剩 3 mm，暂不采用。V8_25 的 M8 方案仅新制件几何可行，须复核连接、焊缝与工具空间。详见 Audit/P0_DIN912.md。两处均未改动现有实体。完成原生引用与干涉、四筋受力校核、抱闸及动态防坠签核、维护试装、紧固件校核、全部图纸回签前禁止下料。

## 零件图计划

P0 9 份，A 组及底座、顶桥板。P1 22 份，其余 B 组和 C 组。全部待出图，单位 mm。

|批次|组|代号|名称|数量|要点|状态|
|---|---|---|---|---:|---|---|
"""+'\n'.join(sorted(md))
P('V8_外协发图说明_2.md').write_text(doc.replace('优先先用','优先用'),encoding='utf8')
print('严禁下料：原生四态及引用、四筋强度与刚度、带闸电机与独立防坠、维护试装、螺钉承压及啮合、5+31 图纸回签。')
