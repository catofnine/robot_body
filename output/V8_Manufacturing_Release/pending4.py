from stage import *
fea=P('../solidworks_fixed_column_V8_FEA/FourGusset_Check')
j=fea/'V8_FEA_4Gusset_Results.json'
assert sha(j).lower()==(fea/'gates_passed.txt').read_text().strip()
d=json.loads(j.read_text(encoding='utf8'))
assert d['can_freeze'] and d['accepted_balance']
assert not P('_staging/Dual_Column_BackToBack_V8_4Gusset.SLDASM').exists()
s=P('V8_外协发图说明_2.md').read_text(encoding='utf-8-sig')
s=s.replace('制造修订 2｜','制造修订 2.2｜四筋复核通过，制造总装待固化｜').replace('须重新核定四筋焊缝、根部刚度和稳定性，旧六筋仿真不能直接沿用。','已复核四筋整体强度、光学台倾角及模态。实际焊缝、地脚和稳定性仍需单独验算。')
s=s.replace('## 工艺与 P0 总图','''## 四筋复核状态

本次仅完成[四筋计算复核](../solidworks_fixed_column_V8_FEA/FourGusset_Check/V8_FEA_4Gusset_Report.md)及 STEP_2 归档对账。**四筋制造总装未另存，保存后重新打开的四态原生干涉检查待执行。** 现有六筋总装及临时压缩记录不可用于代签。目标有效实例数为最低、中位、最高各 81，Travel 80。STEP_2 共 31 种 35 件，267.8753 kg，尚未与另存总装逐项复核。

|四筋工况|峰值 MPa|钢 FoS|7075 FoS|桥板五点最大位移 μm|合成倾角 mrad|
|---|---:|---:|---:|---:|---:|
|双臂侧伸|12.201|114.986|257.717|2.032|0.001071|
|前伸制动|28.761|62.261|326.828|44.010|0.041036|

最高位三项计算门禁通过。CalculiX 2.24 前两阶为 58.933、74.718 Hz。前后向及左右向静力瑞利估算为 55.866、68.899 Hz。沿用 12 处假定刚性支承、刚性滑台和理想接合。背架为保持六筋可比性按 7075 建模，制造指定 6061-T6。未复跑 LC3、LC4。仍须实测确认 DIC 隔振、实际边界和安全装置性能。

## 工艺与 P0 总图''')
s=s.replace('完成四筋受力校核、','完成四筋原生总装签核、局部焊缝与地脚校核、')
P('V8_外协发图说明_2_2.md').write_text(s,encoding='utf8')
print(s[:110])
