from stage import *
fea=P('../solidworks_fixed_column_V8_FEA/FourGusset_Check')
data=json.loads((fea/'V8_FEA_4Gusset_Results.json').read_text('utf8'))
assert data['can_freeze'] and all(data['gates'].values())
out=json.loads(P('Audit/4g_consistency.json').read_text())
assert len(out['poses'])==4 and [x[1] for x in out['poses']]==[81,81,81,80]
st=P('_staging')
src=st/'Dual_Column_BackToBack_V8.SLDASM'
dst=st/'Dual_Column_BackToBack_V8_4Gusset.SLDASM'
assert sha(src)=='59B459C4A0BD4A49711D836ED8E7A88B326360C3FCA319C65FF5CEF1ADC1493F'
assert sha(dst)!=sha(src) and sha(st/'FG_Source_Copy.SLDASM')!=sha(src)
s=P('V8_外协发图说明_2.md').read_text(encoding='utf-8-sig')
s=s.replace('制造修订 2｜','制造修订 2.2｜四筋版｜').replace('须重新核定四筋焊缝、根部刚度和稳定性，旧六筋仿真不能直接沿用。','四筋最高位整体刚度已复核。局部焊缝、实际地脚、根部连接与稳定性仍需单独验算。')
i=s.index('原始装配 83')
j=s.index('## 工艺与 P0')
x,y=data['static_four']
s=s[:i]+f'''仅可将 STEP_2 中的 A 组用于框架询价。

## 四筋复核记录

- 制造总装为 [_staging/{dst.name}](_staging/{dst.name})，原 83 个实例保留，左右两块侧筋在全部配置中压缩。Travel 同时压缩面板锁销。引用目录为 _staging/Parts_4G，62 个文件与 V8 原始归档逐一同哈希。原 Parts 中重新写入的文件全部保留。原装配和临时 FG_Source_Copy 均不得作为发图源。
- 保存后重新打开，通过 SolidWorks 原生四态强制重建、引用及干涉检查。最低、中位、最高、Travel 的有效实例依次为 81、81、81、80，均为 0 对干涉。仅覆盖当前模型的离散姿态。详见 [原生日志](Audit/Interference_V8_4Gusset.txt)。
- [STEP_2 对账](Audit/4g_consistency.json)按零件代号、数量、原生零件与 STEP 的对应归档哈希核对，四态自制件均为 31 种 35 件。[OCCT 复读记录](Audit/STEP_2_OCCT_Recheck.csv)已逐件核验 B-rep 有效性、体积和包围盒。理论净重按 OCCT 体积和修订 2 规定密度计算，不代表实际称量或跨格式逐面公差检验。
- [四筋分析报告](../solidworks_fixed_column_V8_FEA/FourGusset_Check/V8_FEA_4Gusset_Report.md)覆盖最高位 LC1、LC2 和模态。最低钢件 FoS {min(v['fos']['355'] for v in (x,y)):.3f}，最低 7075 FoS {min(v['fos']['503'] for v in (x,y)):.3f}，最大合成倾角 {max(v['optical']['tipping_angle_mrad'] for v in (x,y)):.6f} mrad，第一阶 {data['modes_four'][0]['hz']:.3f} Hz。三项计算门禁通过。
- 计算沿用理想接合、刚性滑台和 12 个假定支承区。屏幕背架按原仿真 7075 对照，制造指定 6061-T6，实际材料、抱闸电机及安装边界需在最终工况确认。未复跑扭转和抱死冲击，未验证实际防坠性能。DIC 隔振与实机动态辨识仍待落实。

'''+s[j:]
s=s.replace('完成四筋受力校核、','完成局部焊缝与地脚校核、')
P('V8_外协发图说明_2_2.md').write_text(s,encoding='utf8')
docs=[dst,P('V8_外协发图说明_2_2.md'),P('Audit/4g_consistency.json'),P('Audit/Interference_V8_4Gusset.txt'),P('Audit/4g_after.json')]
P('Audit/SHA256_4G.txt').write_text(''.join(sha(p)+'  '+str(p)+'\n' for p in docs),encoding='utf8')
print(dst.resolve(),sha(dst))
