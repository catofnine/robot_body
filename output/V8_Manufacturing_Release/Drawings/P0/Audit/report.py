from pathlib import Path as P
import json,csv,hashlib
A=P('Audit')
feats=json.loads((A/'features.json').read_text('utf8'))
log=(A/'readonly.log').read_text('gbk',errors='replace') if (A/'readonly.log').exists() else ''
def ok(n):
 return ('DONE '+n in log and all((P(f)/(n+'_SW.'+e)).exists() for f,e in [('SLDDRW','SLDDRW'),('DWG','dwg')]))
s="""# V8 四筋版 P0 工程图审查记录

**DRAFT / 询价评审版，待回签后方可下料。** 仅按原制造包范围用于框架询价。孔、配合、焊接、装夹、检验方案仍需回签。

## 交付与使用

- Gemini 评审用 To_Gemini_P0_Drawings，含 9 张零件、3 张工艺图的矢量 PDF 和 210 dpi PNG，共 24 个文件。孔号查对应零件图的坐标表，详见 Audit/P0_Feature_Check.csv。
- _VEC 是通过 robot_cad 和 SolidWorks 读取原始零件解析边界、导出 AP214 后，由本地 Python 制图的矢量审图版。dsh-cad 的 occt.ts WASM 复读验证实体及体积。投影包含辅助轮廓与透视线框，未自动消隐，按标注和坐标表核查，严禁量图加工。等轴测及工艺示意不供取数。
- 工艺图使用签核装配中位状态的实际变换。工艺图 01 仅显示 A 组七件，B 面为导轨安装面，A 面为共用底法兰底面。图 02 采点为示意。图 03 配铰位置按装配坐标给出。
- _SW 为 SolidWorks 原生工程图及其 DWG 导出。保留 Source_RO 与 SLDDRW 的相对位置。原生视图关联只读零件，尺寸注记、剖面示意和引线采用图纸草图和注释，不随几何自动更新。孔号与位置请对照 _VEC。中文字体、装配基准和公差框仍需制图员回签。原生 PDF 试导出曾因中文注记截断，Audit 内试印件、Trials_NotForRelease 及所有调试文件均不得交付。
- 文件完整性按 Audit/P0_Delivery_Check.csv 和 SHA256_Deliverables.txt 核对。GB 模板使用本机 SOLIDWORKS 2024 templates/gb_a1、gb_a2、gb_a3，第一角法，mm。公差代号和工艺阈值按本次任务书记录，未作标准有效性审定。

## 审计例外

初检 795 个历史文件、62 个 Parts_4G 零件及总装均匹配。原生输入的 63 个文件当时均未设置 Windows 只读位。2026-12-22 20:59:49 至 21:00:07 完成九件实体提取，21:09:07 为旧监听最后记录的心跳。恢复任务时发现九件源零件于当日 21:09:24 至 21:09:26 发生修改，哈希与时间均不同，不能断言只更改了元数据，也无法根据时间确认写入进程。签核总装和其余 53 件未变，未回写、还原或重置基线。详见 Audit/P0_signed_delta.csv。原 Parts_4G 当前不通过完整性检查。

按后续明确授权，从 V8 原归档只读复制九件至 Source_RO，逐件核对签核时 SHA-256，副本强制只读。Audit/Source_RO.json 为其独立清单，不替代签核清单。原生出图仅可使用 P0ReadOnly 入口。禁止重新调用旧 P0Bridge 扫描已变化的目录。

## 孔系与待签项

- 底座 Ø10.2 深 16，余厚 4，共 12 处。不能仅以圆柱面确认 M12 有效牙深。四处 Ø10 深 12.1 与法兰通孔同轴。另有八处 Ø6.8 深 14、四处 Ø5 深 10，螺纹与用途待签。
- 法兰 12 个 Ø13.5 通孔，直段 9.15，锥深 6.85。按边界圆计算口径约 Ø27.198，夹角约 89.9916°。与名义值的差异须回签，不据此判废。另有两处 Ø24 局部段及两侧长槽和让位槽。保留 ISO 10642 方案待核。
- 桥板八处 Ø9 通孔，沉头实测 Ø18.198，锥深 4.6。两处 Ø8 通孔，另有八处 Ø6.8 深 14。H7 为拟定要求，须实物检验。
- 柱体各 68 孔位，含导轨面 40 个 Ø4.2 深 12。左右件独立核对，清根槽 1×1 仅作工艺示意。四筋独立出图，未指定倒角、焊脚、坡口及检验方案须回签。

|零件代号|包围盒 mm|体积 cm³|SW 与 DWG 保存回执|
|---|---|---:|---|
"""
for n,g in feats.items():s+=f"|{n}|"+' × '.join(f'{i:g}' for i in g['size'])+f"|{g['volume']/1000:.5f}|"+('完成' if ok(n) else '待确认')+'|\n'
P('P0_审图说明.md').write_text(s,encoding='utf8')
print(sum(ok(n) for n in feats),'SW complete')

