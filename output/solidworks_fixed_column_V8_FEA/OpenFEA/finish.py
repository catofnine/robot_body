import json,shutil,hashlib
from pathlib import Path
from PIL import Image
root=Path('..')
dest=root/'To_Gemini'
def read(p):return Path(p).read_text(encoding='utf-8-sig')
def load(p):return json.loads(read(p))
def put(p,s):p.write_text(s,encoding='utf-8')
j=root/'V8_FEA_Results.json'
r=root/'V8_FEA_Simulation_Report.md'
g=root/'Gemini交接说明.md'
m=load('fine/modes.json')
b=load('modes.json')
a=load('ray.json')
data=load(j)
for p in [j,r,g]:
 backup=Path('prior_'+p.name)
 if not backup.exists():shutil.copy2(p,backup)
table='|阶次|粗网格 Hz|细网格 Hz|周期 s|X %|Y %|Z %|\n|---|---:|---:|---:|---:|---:|---:|\n'
for i,t in enumerate(m):
 table+='|%d|%.3f|%.3f|%.6f|%.5f|%.5f|%.5f|\n'%(i+1,b[i]['hz'],t['hz'],t['period_s'],*t['xyz_percent'])
compare='|方向|静力峰值 mm|瑞利 Hz|对应模态|CalculiX Hz|相对差|\n|---|---:|---:|---:|---:|---:|\n'
for k,i in [('Y',0),('X',1)]:
 f=a[k]['affine']['hz']
 z=m[i]['hz']
 a[k].update(mode=i+1,delta_percent=100*(f/z-1))
 compare+='|%s|%.7f|%.3f|%d|%.3f|%.2f%%|\n'%({'Y':'−Y','X':'+X'}[k],a[k]['peak_mm'],f,i+1,z,a[k]['delta_percent'])
gates='FoS ≥ 2.5 通过（钢 57.72，铝 257.58） · 静倾角 < 0.2 mrad 通过（最大 0.040956） · 一阶 > 25 Hz 通过（58.982 Hz）'
extra=f"""
## 2026-12-16 双路线复核

{gates}

三项仅在假定刚性支承和滑台刚度上限下通过，无法据此直接批准投产。原生频率授权失败记录保留，本轮未重试该功能。

### CalculiX 2.24 模态分析

robot_cad 从 V8_FEA_Idealized 导出 AP214，任务 81d63667-134d-4357-8d2a-8fb82b48c1cd。Gmsh 4.15.2 对 47 个实体共形剖分，共节点接合。固定 12 个假定支承环的下表面（Z = −2 mm），六组质量刚性连接到安装面。质心坐标单位 mm，光学系统 (0,−20,1460)，电机 (±188,132,140)，屏幕 (0,145,1150)，双臂 (±480,−180,1020)。双臂连接面为 X = ±262 mm。

沿用 V8FEAFinal.bas 材料输入，依次列出弹性模量 MPa、泊松比、密度 kg/m³。钢 (210000,0.30,7850)，7075-T6 (71700,0.33,2810)，滑槽铝 (69000,0.33,2700)，理想刚性连接与支承 (2100000,0.30,1)。

{table}
C3D4 粗网格 90574 节点、320165 单元，细网格 146634 节点、536991 单元。两档均单一连通域、正体积。细网格有 4 条质量警告、0 错误。一阶细化下降约 2.05%，四阶约 7.47%。线性四面体可能高估弯曲刚度，尚未证明网格收敛。振型图按相对幅值归一化，放大显示。

细网格含远程质量共 316.300 kg，SolidWorks 为 316.767 kg。原始 .dat 方向总质量约 38.68、52.36、50.90 t，与物理质量不符，原因待核。表中有效质量比由 FRD 振型独立积分，按 (φᵀMr)² / [(φᵀMφ) M总] 计算，r 为各轴单位平移。实体采用一致质量，六处安装面拟合刚体运动并换算质心位移。六阶广义质量均在 1 t 归一值的 0.004% 以内。前六阶不代表全部方向质量。

### SolidWorks Simulation Standard 静力瑞利交叉校验

{compare}
通过进程内 Rayleigh.bas 分别施加 9.81 m/s²，两个算例各 581507 节点、330805 单元，求解返回码均为 0。−Y 结果对象读取失败，两个方向均读取 GEN/LCD 并逐一核对 OUT 最大合位移和节点号。用 14 邻点局部加权仿射插值映射至细网格，按 f = √(|uᵀMa| / (uᵀMu)) / (2π) 积分，含六组质量。最近邻复算差异均小于 0.002 Hz。该估计使用独立静力位移场和共用质量积分，未直接提取 SolidWorks 质量矩阵。

方向按有效质量主导分量匹配。两路线离散和连接处理不同，瑞利估值不构成另一模型的严格上界。建议以二次单元复算并通过试验辨识实际安装刚度。原始输入、求解日志和复算脚本位于 OpenFEA，细网格位于 fine 子目录，水平静力文件位于 Rayleigh_X、Rayleigh_Y。
"""
s=read('prior_'+r.name).replace('SolidWorks Simulation 已完成 4/5 项求解。','四项静力采用 SolidWorks，模态采用 CalculiX，双向瑞利校验见末节。').replace('FEA_Modal_Highest | 求解器报错','FEA_Modal_Highest | 原生授权失败，开源已完成').replace('25 Hz，未判定','25 Hz，开源模型通过').replace('云图归档 4/6','云图归档 6/6').replace('仍待模态、','仍待实测模态、')
put(r,s+extra)
put(g,'# Gemini 交接说明\n\n'+gates+'\n\n请连同报告、JSON、四张静力图及两张振型图审核。静力应力图沿用原生节点结果，模态来自 CalculiX。重点复核假定支承刚度、网格敏感性、方向质量重算及两路线差异。暂不建议直接发图投产。\n')
data['modal_open_source']=dict(solver='CalculiX 2.24',coarse=b,fine=m,participation='FRD consistent mass integration including six remote masses, raw DAT totals inconsistent',mesh_warnings=4)
data['horizontal_rayleigh']=a
data['acceptance_gates']['一阶固有频率 > 25 Hz']='通过（CalculiX，理想支承）'
data['scope']='仅限理想化模型，禁止据此直接放行生产'
data['plots_delivered']=list(dict.fromkeys(data['plots_delivered']+data['plots_pending']))
data['plots_pending']=[]
put(j,json.dumps(data,ensure_ascii=False,indent=2))
for p in [r,g,j]+[root/q for q in data['plots_delivered']]:
 t=dest/p.name
 if p.exists():
  shutil.copy2(p,t)
  assert p.read_bytes()==t.read_bytes()
 if t.suffix=='.png':
  with Image.open(t) as img:print(t.name,img.size);img.verify()
assert load(dest/j.name)==data
print(table,compare,gates)
