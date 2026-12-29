# Robot Body · 工程交付索引

[打开最新 Gemini 交接](告诉Gemini/README.md)

main 保存 output 的工程成果，codex/gemini 仅含审查资料。请先核对 GitHub 最新提交，再阅读下列文件。

## 当前版本 RB-V8-R5-20261224

**DRAFT / 询价评审版，严禁下料与投产**

2026-12-29 续审。三维 Rev 2，P0 Rev 5 三张替换图，P1 全部 22 张，BOM Rev 4。四态 0 干涉仅适用于现有电机占位件。SS1 原生实体未通过，压板暂不钻孔，最终 FEA 暂缓。

1. [审查要求](告诉Gemini/20261224_Rev2_Full/给Gemini的提示词.md) · [资料清单](告诉Gemini/20261224_Rev2_Full/资料清单.csv) · [阶段审图 ZIP](告诉Gemini/20261224_Rev2_Full/RB-V8-R5-20261224.zip)
2. [发图说明](V8_Manufacturing_Release/V8_外协发图说明_Rev4.md) · [BOM](V8_Manufacturing_Release/V8_Manufacturing_BOM_Rev4.xlsx) · [电机核查](V8_Manufacturing_Release/Audit/Delta_SS1_核查.md) · [四态摘录](告诉Gemini/20261224_Rev2_Full/四态核查摘录.txt)
3. [P0](V8_Manufacturing_Release/Drawings/P0/Rev5/PDF/) · [P1-A](V8_Manufacturing_Release/Drawings/P1/Rev2/PDF/) · [P1-B](V8_Manufacturing_Release/Drawings/P1-B/Rev1/PDF/) · [P1-C](V8_Manufacturing_Release/Drawings/P1-C/Rev1/PDF/)

## 历史版本

### RB-P0-R4-20261224

**DRAFT / 询价评审版，严禁下料与投产**

本次仅修订二维审图件和 BOM。V8_12 有四处孔口相交待核实。三维 Rev 1 与仿真结果沿用原档。

1. [任务与待批项](告诉Gemini/20261224_P0_Rev4/给Gemini的提示词.md) · [双路径清单](告诉Gemini/20261224_P0_Rev4/资料清单.csv) · [ZIP](告诉Gemini/20261224_P0_Rev4/RB-P0-R4-20261224.zip)
2. [P0 Rev 4](V8_Manufacturing_Release/Drawings/P0/Rev4/To_Gemini_P0_Drawings/) · [P1-A 草图](V8_Manufacturing_Release/Drawings/P1/Rev1/PDF/) · [孔表](告诉Gemini/20261224_P0_Rev4/P1_Feature_Check.csv)
3. [线压字检查](告诉Gemini/20261224_P0_Rev4/Line_Text_Check.csv) · [BOM Rev 3](告诉Gemini/20261224_P0_Rev4/V8_Manufacturing_BOM_Rev3.xlsx) · [外协说明](告诉Gemini/20261224_P0_Rev4/V8_外协发图说明_Rev3.md)

## 历史版本

### RB-P0-R3-20261224

**DRAFT / 询价评审版，严禁下料与投产**

三维 Rev 1 保持不变。本次只修订 P0 矢量图 Rev 3、BOM Rev 2 和仿真说明。旧图孔 17 顶径误标已纠正。

1. [审查任务与待决项](告诉Gemini/20261224_P0_Rev3/给Gemini的提示词.md) · [资料清单](告诉Gemini/20261224_P0_Rev3/资料清单.csv) · [审图 ZIP](告诉Gemini/20261224_P0_Rev3/RB-P0-R3-20261224.zip)
2. [12 份图纸](V8_Manufacturing_Release/Drawings/P0/Rev3/To_Gemini_P0_Drawings/) · [BOM](告诉Gemini/20261224_P0_Rev3/V8_Manufacturing_BOM_Rev2.xlsx)
3. [外协说明](告诉Gemini/20261224_P0_Rev3/V8_外协发图说明_Rev2.md) · [仿真边界](告诉Gemini/20261224_P0_Rev3/V8_FEA_4Gusset_Rev1_Report_Rev3.md) · [图面核查](告诉Gemini/20261224_P0_Rev3/P0_Rev3_Delivery.csv)

## 旧版本记录

### RB-P0-R2-20261224

三维 Rev 1、P0 图纸 Rev 2。DRAFT / 询价评审版，严禁下料与投产。

1. [外协说明](V8_Manufacturing_Release/V8_外协发图说明_Rev1.md)
2. [P0 审图](V8_Manufacturing_Release/Drawings/P0/Rev2/To_Gemini_P0_Drawings/)
3. [增量复核](solidworks_fixed_column_V8_FEA/FourGusset_Rev1_Check/V8_FEA_4Gusset_Rev1_Report.md)
4. [来源差异说明](告诉Gemini/20261224_P0_Rev2/Historical_Diff_62_vs_9.md)

## 旧版本记录（已取代）

1. [P0 Rev 1 修订决策](V8_Manufacturing_Release/Drawings/P0/Rev1/P0_Rev1_修订决策.md)
2. [Rev 1 零件及工艺审图件](V8_Manufacturing_Release/Drawings/P0/Rev1/To_Gemini_P0_Drawings/)
3. [焊脚净距计算](V8_Manufacturing_Release/Drawings/P0/Rev1/Audit/Weld_Clearance.csv)
4. [四筋有限元复核](solidworks_fixed_column_V8_FEA/FourGusset_Check/V8_FEA_4Gusset_Report.md)
5. [外协说明](V8_Manufacturing_Release/V8_外协发图说明_2_2.md)

早期 P0 图纸 Rev 1 仅记录当时的待签方案。原生图、三维模型和矢量修订稿需分别核对。Parts_4G 有九项已知历史差异，详见 [P0 审图记录](V8_Manufacturing_Release/Drawings/P0/P0_审图说明.md)。如有更新版本，优先阅读最新签核记录。

## Gemini 审查提示

请先列明本次读取的文件版本、路径和无法读取的类型。对照修订决策、孔表和焊缝净距逐项审查，区分实测、设计要求、待签建议和已实施改动。对每项问题给出证据、影响和建议。请勿默认二进制模型已被解析。

本仓库排除运行环境、恢复文件、下载缓存、调试试印件和大体积原始求解结果。完整数据保留在本地。
