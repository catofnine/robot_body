from stage import *
import runpy
a=P('Audit')
d=json.loads((a/'geometry.json').read_text())
inv=json.loads(P('inventory.json').read_text())
assert collections.Counter(k.split(':')[0] for k,g,b in d['instances'])=={k:n for k,n,g,f in inv}
for fn in ['OCCT_V8_Check.json','XI1305_Axial_Access_V8.json']:
 shutil.copyfile(P('_staging/Audit')/fn,a/fn)
c=json.loads((a/'OCCT_V8_Check.json').read_text())
def save(path,txt):path.write_text(txt,encoding='utf8')
log="""V8 制造包｜仅限框架询价，严禁下料

原生检查未执行。McpBridgeDispatcher.bas 的 AssertWorkFile 和 run_macro 仅允许 FEA。未打开原生总装，未改写引用。_staging 的 1 个 SLDASM 和 62 个 SLDPRT 与制造原件逐字节一致，仅证明副本齐全。原始验证日志在三个定高配置各记录 83 个引用，不能证明副本引用已重定向。ColumnV8.bas 对 Travel 明确执行锁销 SetSuppression2(0)，禁止宣称四态均无压缩。

独立 OCCT 检查｜使用制造版 STEP 副本，按原 audit-v8.mjs 变换重构，按实例代号和数量与 INSERT 清单逐项匹配。仅检查所列离散姿态。原脚本对机械臂略过 isValid 检查。包围盒各轴重叠超过 0.0002 mm 才求交，报告交集体积超过 0.01 mm³ 的配对。未额外豁免任何配对，未建模紧固件不在检查范围。
"""
for t in c['audit']:
 log+=f"{t['name']}   {t['instances']} 实例   {len(t['interference'])} 对\\n".replace('\\n',chr(10))
 for pair in t['interference']:log+=json.dumps(pair,ensure_ascii=False)+chr(10)
log+="""
侧筋溯源｜全局 mm
V6 左右均为 60×10×140，左 Y −42…−32，右 Y 32…42，Z 36…176。V7 build-v7.mjs 第 89–96 行从 V6 导入。首刀 |X| 159.95…220.2，Y 31.8…42.2，Z 35.8…95.2。未镜像 Y，左侧去除 0，右侧去除 18083.429 mm³。左侧另切 Y −38.2…−31.8 和 −35.2…−31.8 的两级局部让位，两侧最后对缓冲区局部切除。V8 的 Extra_Global.tsv 沿用 V7-15，ColumnV8.bas 读入 STEP。重放后两侧与 V8 对称差体积绝对值均 < 1e-6 mm³。设计注释明确为根部传动避让，几何可复现，不能据此确认右侧切掉整个筋脚已获批准。
左 X −220…−160，右 X 160…194.629。右筋底面 Z95.2 距法兰顶面 Z36 达 59.2，需复核根部焊接传力和 BK15 让位。坐标与各刀证据见 MCP.json、geometry.json。

倒置电机｜V7 build-v7.mjs 第 141–142 行及 V8_19 STEP
双侧轴心 X ±188，Y132。轴端 Z30，安装面 Z65，尾面 Z213.3。相对底座底面 Z0 尾面高度 213.3，轴端距底座上表面 10。加长方向 +Z，35/45 mm 后尾面 Z248.3/258.3。以 80×80 截面扩展，对全部其他组件扫掠包围盒检查。Y129/132/135 时，离承载板横向至少约 6/9/12 mm。Y132 时尾部投影与后跨板 Y92 齐边，按后板 Z520 保守计轴向余量 306.7，加长后 271.7/261.7 mm。Y129 时投影重叠，Y135 时上方未见同投影障碍。仅机身加长包络通过，不含接头、尾盖变化、制动线缆和拆装工具。

维护可达性
V8_11 为供应商包络，V7 build-v7.mjs 第107–114行的 V8_17 前身只建法兰、过孔和安装孔。最低位螺母 X 绝对值最大 217，承载板内面 222，外侧名义余量 5 mm，不能视为注油通道。需油嘴实物方向、伸出量、油枪与软管模型。未验证注油。
V8_12 每侧 5×M5，PCD110。按 XI1305 既有姿态从局部 Y−182.005 沿 −Y 探入 60 mm。Ø4.7、5.4 直杆五孔均通过，Ø6 五孔各与臂座相交约 20.30 mm³，Ø8、10 亦受阻。该试验检查贯穿孔直杆，未验证真实扳手转角、螺帽、接杆和装配顺序。见 XI1305_Axial_Access_V8.json。
"""
save(a/'Interference_V8.txt',log)
z=runpy.run_path('bom.py')
md=z['md'];summary=z['summary']
assert len(md)==33 and len([x for x in md if 'P0' in x])==11
doc="""# V8｜仅限框架询价，严禁下料

当前自制件 33 种、37 件，按制造版 STEP 净体积及终审密度估算 **268.044 kg**。含原护罩包络，不含焊材、加工余量和外购件。护罩改版及侧筋修正后须重算。

|工艺组|图号数|件数|净重 kg|
|---|---:|---:|---:|
"""+chr(10).join(f'|{g}|{v[0]}|{v[1]}|{v[2]:.3f}|' for g,v in summary.items())+"""
 
## 材料与工艺锁定

- V8_06 归 C 组，7075-T6，密度 2.81 g/cm³，单件 3.598 kg，两件 7.196 kg。取消单侧增重 6.453 kg 的换钢方案。
- V8_02 按 Q355B 焊件询价，焊前基准面预留 2–3 mm，焊后 550–600℃ 炉内去应力退火，再龙门精铣。底面 A 平面度 0.03 mm，导轨面 B 对 A 垂直度 0.04 mm，清根槽 1×1 mm，顶面对 A 平行度 0.04 mm。热处理曲线、焊接工艺及材质证明须回签。
- V8_29 为 6061-T6 供货，黑色阳极氧化。V8_28 为 6061-T651 预拉伸板，对称粗精铣。右轨含 11 档卡槽。四条黑色 POM 厚 3 mm。
- V8_17 保持钢材，降本建议不作为代料批准。V8_31/32 深腔内角按 ≥ R5 复核，护罩改 1.5 mm 折弯待出展开图。本轮修订限清单与工艺要求，未改 CAD。

## 下料阻断

1. 右侧筋在根部让位后距法兰 59.2 mm，必须确认焊接落脚、受力及左右避让。禁止直接镜像。
2. RS1 无抱闸，须选带抱闸型号并验证接头与布线。Zimmer MKS2001A 须获厂家动态防坠确认或升级型号。
3. 需核实制造副本引用、压缩状态及原生干涉，补验注油与扳手空间。STEP 扫描不能代替原生签核。详见 Interference_V8.txt。
4. 底座法兰及正面跨板评估 ISO 10642 改 DIN 912 圆柱头沉孔 10.9/12.9 级，核对板厚、头部空间、啮合与扭矩。不得仅换螺钉。
5. 关闭上述问题后，补齐并回签下列 5 份总图及工艺文件、33 份零件图。仅 A 组框架可询价。B、C 组为内部复核清单。

## 五份总图及工艺文件

1. 双柱组焊总图，含焊序、焊脚、热处理和 2–3 mm 精铣余量
2. 装配基准与三坐标检验图
3. 销孔合装配铰图
4. 护罩钣金展开图，含折弯方向与固定方式
5. 最终紧固件明细表

## 零件图排期（全部待出）

P0 共 11 份，A 组及底座、光学桥板。P1 共 22 份，其余 B 组及 C 组。尺寸单位 mm。

|优先级|组别|完整图号|名称|数量|工艺重点|状态|
|---|---|---|---|---:|---|---|
"""+chr(10).join(sorted(md))
save(P('V8_外协发图说明.md'),doc)
g=P('To_Gemini')
for f in [P('V8_制造.xlsx') if False else P('V8_Manufacturing_BOM.xlsx'),P('V8_外协发图说明.md'),a/'Interference_V8.txt']:shutil.copyfile(f,g/f.name)
save(g/'Gemini交接说明.md','''# V8 终审核对｜仅限框架询价，严禁下料

请结合本目录 BOM、说明和检查日志审核右筋落脚、抱闸机型及线缆、动态防坠、维护可达性和 5+33 份图纸计划。区分独立 OCCT 检查与尚未完成的 SolidWorks 原生检查。材料以修订清单为准。Excel 模型链接仅在制造包原目录有效。''')
print(log)
