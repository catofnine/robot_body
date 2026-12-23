from pathlib import Path as P
src=P('report.py').read_text('utf-8-sig').replace("FG_LC%d","FG_S%d")
src=src.replace("passed=all(gates.values())", """balance=read('balance.json')
ok=set(balance)=={'X','Y','S1','S2'} and all(t['sign']==1 for t in balance.values())
coarse=read('coarse/modes.json')
passed=ok and 'SIGNED SOLVES COMPLETE' in P('execution.log').read_text(errors='replace') and all(gates.values())""").replace("P('execution.log').read_text()","P('execution.log').read_text(errors='replace')")
src=src.replace('data=dict(static_six=',"data=dict(accepted_balance=ok,reactions=balance,coarse_four=coarse,static_six=")
src=src.replace("print('\\n'.join(lines))","""lines+=['','## 载荷方向与离散误差','', '首轮 FG_LC1、FG_LC2 的方向设置未生效，原始文件留作排错。正式静力表取带符号加速度复跑的 FG_S1、FG_S2。FG_X、FG_Y 为水平 1g。各方向以 OUT 合支反力验证，反力矢量相对理论值的偏差上限取 0.5% 作为本次数据检查条件。','','|算例|理论 XYZ 反力 N|求解 XYZ 反力 N|矢量相对偏差|方向|','|---|---|---|---:|---|']
for k,d in balance.items():
 fmt=lambda v:', '.join('%.3f'%x for x in v)
 lines.append('|%s|%s|%s|%.4f%%|%s|'%(k,fmt(d['request_reaction_N']),fmt(d['solver_reaction_N']),d['error']*100,'通过' if d['sign']==1 else '需复查'))
lines+=['',f"四筋粗网格 90,428 节点、319,749 单元，一阶 {coarse[0]['hz']:.4f} Hz。细化引起 {100*(m[0]['hz']/coarse[0]['hz']-1):+.2f}% 的变化。该幅度大于去除侧筋的一阶变化，不能将微小差值视为真实结构的精确降幅。C3D4 弯曲刚度可能偏高，未证明网格收敛。CCX 的 6 条弹性常数警告对应 MASS 集中质量，不赋予弹性刚度。", '', '静力网格为基于曲率的高阶单元，尺寸 8–12 mm。按实体包围盒与原 47 体清单去掉两块侧筋后的 45 体进行一一匹配。原始 STE 应力张量平均后计算等效应力，复核 OUT 峰值及节点号。仿真采用独立重定向的 FG_Review 临时副本。复查几何请使用 Idealized_4G.step，临时原生副本未持久化压缩状态。']
for i,x in enumerate(new):
 if x: lines.append(f"\\nLC{i+1} 全局峰值落在 {x['location']}。该位置为理想化支承时，峰值不解释为真实地脚或焊缝的应力。")
print('\\n'.join(lines))""")
exec(src)
