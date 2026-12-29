# Gemini 审图交接

## 当前版本 RB-V8-R5-20261224

**DRAFT / 询价评审版，严禁下料与投产**

2026-12-29 续审。三维 Rev 2，P0 Rev 5 三张替换图，P1 全部 22 张，BOM Rev 4。四态 0 干涉仅适用于现有电机占位件。SS1 原生实体未通过，压板暂不钻孔，最终 FEA 暂缓。

1. [审查要求](20261224_Rev2_Full/给Gemini的提示词.md) · [资料清单](20261224_Rev2_Full/资料清单.csv) · [阶段审图 ZIP](20261224_Rev2_Full/RB-V8-R5-20261224.zip)
2. [发图说明](../V8_Manufacturing_Release/V8_外协发图说明_Rev4.md) · [BOM](../V8_Manufacturing_Release/V8_Manufacturing_BOM_Rev4.xlsx) · [电机核查](../V8_Manufacturing_Release/Audit/Delta_SS1_核查.md) · [四态摘录](20261224_Rev2_Full/四态核查摘录.txt)
3. [P0](../V8_Manufacturing_Release/Drawings/P0/Rev5/PDF/) · [P1-A](../V8_Manufacturing_Release/Drawings/P1/Rev2/PDF/) · [P1-B](../V8_Manufacturing_Release/Drawings/P1-B/Rev1/PDF/) · [P1-C](../V8_Manufacturing_Release/Drawings/P1-C/Rev1/PDF/)

## 历史版本

### RB-P0-R4-20261224

**DRAFT / 询价评审版，严禁下料与投产**

本次仅修订二维审图件和 BOM。V8_12 有四处孔口相交待核实。三维 Rev 1 与仿真结果沿用原档。

1. [任务与待批项](20261224_P0_Rev4/给Gemini的提示词.md) · [双路径清单](20261224_P0_Rev4/资料清单.csv) · [ZIP](20261224_P0_Rev4/RB-P0-R4-20261224.zip)
2. [P0 Rev 4](../V8_Manufacturing_Release/Drawings/P0/Rev4/To_Gemini_P0_Drawings/) · [P1-A 草图](../V8_Manufacturing_Release/Drawings/P1/Rev1/PDF/) · [孔表](20261224_P0_Rev4/P1_Feature_Check.csv)
3. [线压字检查](20261224_P0_Rev4/Line_Text_Check.csv) · [BOM Rev 3](20261224_P0_Rev4/V8_Manufacturing_BOM_Rev3.xlsx) · [外协说明](20261224_P0_Rev4/V8_外协发图说明_Rev3.md)

## 历史版本

### RB-P0-R3-20261224

**DRAFT / 询价评审版，严禁下料与投产**

三维 Rev 1 保持不变。本次只修订 P0 矢量图 Rev 3、BOM Rev 2 和仿真说明。旧图孔 17 顶径误标已纠正。

1. [审查任务与待决项](20261224_P0_Rev3/给Gemini的提示词.md) · [资料清单](20261224_P0_Rev3/资料清单.csv) · [审图 ZIP](20261224_P0_Rev3/RB-P0-R3-20261224.zip)
2. [12 份图纸](../V8_Manufacturing_Release/Drawings/P0/Rev3/To_Gemini_P0_Drawings/) · [BOM](20261224_P0_Rev3/V8_Manufacturing_BOM_Rev2.xlsx)
3. [外协说明](20261224_P0_Rev3/V8_外协发图说明_Rev2.md) · [仿真边界](20261224_P0_Rev3/V8_FEA_4Gusset_Rev1_Report_Rev3.md) · [图面核查](20261224_P0_Rev3/P0_Rev3_Delivery.csv)

## 旧版本记录

### 历史交接 · 三维 Rev 1 / P0 图纸 Rev 2

**RB-P0-R2-20261224 · DRAFT / 询价评审版，严禁下料与投产**

1. [审查任务](20261224_P0_Rev2/给Gemini的提示词.md) 与 [外协说明](20261224_P0_Rev2/V8_外协发图说明_Rev1.md)
2. [12 份 PDF 和 210 dpi 预览](../V8_Manufacturing_Release/Drawings/P0/Rev2/To_Gemini_P0_Drawings/) 与 [孔表](20261224_P0_Rev2/P0_Feature_Check_Rev2.csv)
3. [焊脚净距](20261224_P0_Rev2/Weld_Clearance_Rev1.csv)、[原生检查](20261224_P0_Rev2/Interference_V8_4Gusset_Rev1.txt)、[增量仿真](20261224_P0_Rev2/V8_FEA_4Gusset_Rev1_Report.md)
4. [BOM](20261224_P0_Rev2/V8_Manufacturing_BOM_Rev1.xlsx)、[资料清单](20261224_P0_Rev2/资料清单.csv)、[完整审图 ZIP](20261224_P0_Rev2/RB-P0-R2-20261224.zip)

总装、STEP_3 及原生图在 main 分支的 output/V8_Manufacturing_Release 下。P0 Rev 1 的候选方案已由本轮取代，旧交接保留在 [20261223_P0_Rev1](20261223_P0_Rev1/)。无法读取 PDF 时可先读 [图纸文字](20261224_P0_Rev2/图纸文字.md)，须说明未做图形检查。
