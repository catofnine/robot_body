import json,runpy,hashlib,sys
from pathlib import Path as P
def read(p):return json.loads(P(p).read_text('utf-8-sig'))
def sha(p):return hashlib.sha256(P(p).read_bytes()).hexdigest()
optics=runpy.run_path('../Write-FEA-Report.py')['optics']
def case(p):
 if not (p/'material_fos.json').is_file():return None
 f=read(p/'material_fos.json')
 o=optics(read(p/'optical_nodes.json')['records'])
 fm={str(i):min(m['minimum_fos'] for m in f['mesh_bodies'] if m['yield_mpa']==i) for i in [355,503,240]}
 return dict(stress_mpa=f['maximum_von_mises_mpa'],fos=fm,optical=o,location=f.get('location'))
old=[case(next(P('../Results').glob('FEA_LC%d_*'%i))) for i in (1,2)]
new=[case(P('FG_LC%d'%i)) for i in (1,2)]
m=read('fine/modes.json');base=read('../OpenFEA/fine/modes.json')
rb=read('../OpenFEA/ray.json');r=read('ray.json') if P('ray.json').is_file() else {}
geom=P('step_check.json').exists() and len(read('step_check.json'))==45
assert len(m)==6 and len(base)==6
gates={'FoS ≥ 2.5':min(min(x['fos'].values()) for x in new)>=2.5 if all(new) else None,'合成倾角 < 0.2 mrad':max(x['optical']['tipping_angle_mrad'] for x in new)<.2 if all(new) else None,'f1 > 25 Hz':m[0]['hz']>25}
passed=all(gates.values()) and geom and set(r)=={'X','Y'} and 'ALL FOUR SOLVED' in P('execution.log').read_text()
reason='通过本轮三项数值门禁，允许在隔离制造副本另存并做原生检查。' if passed else '不放行制造总装固化。缺项不得按通过计。'
if False in gates.values():reason='存在未达标项，暂停固化。'
lines=['# V8 双柱四筋复核','',reason,'','## 最高位静力对照','','|工况|筋数|全局峰值 MPa|钢 FoS|7075 FoS|6061 FoS|桥板五点最大位移 μm|合成倾角 mrad|','|---|---:|---:|---:|---:|---:|---:|---:|']
for i in range(2):
 for j,d in [(6,old[i]),(4,new[i])]:
  lead=f'|LC{i+1}|{j}|'
  if not d:lines.append(lead+'待验证|—|—|—|—|—|');continue
  o=d['optical']
  lines.append(lead+'|'.join(f'{x:.6f}' for x in (d['stress_mpa'],*d['fos'].values(),o['max_displacement_um'],o['tipping_angle_mrad']))+'|')
lines+=['','全局应力包含刚性代理体。分材料 FoS 仅按承载件的节点平均应力和 355、503、240 MPa 名义屈服计算。V8_27 取四角和中心，合成倾角按绕 X、Y 小转角平方和开根号计算，偏航单列于 JSON。','','## CalculiX 2.24 与静力瑞利法','','|阶次|六筋 Hz|四筋 Hz|变化 %|四筋 X %|Y %|Z %|','|---:|---:|---:|---:|---:|---:|---:|']
for a,b in zip(base,m):
 lines.append('|%d|%.5f|%.5f|%+.3f|%.5f|%.5f|%.5f|'%(b['mode'],a['hz'],b['hz'],100*(b['hz']/a['hz']-1),*b['xyz_percent']))
lines+=['','|1g 方向|主导阶次|六筋瑞利 Hz|四筋瑞利 Hz|四筋相对 CCX 偏差|','|---|---:|---:|---:|---:|']
for i,k in enumerate('YX'):
 v=r.get(k,{}).get('affine',{}).get('hz')
 end=f"{v:.4f}|{100*(v/m[i]['hz']-1):+.2f}%|" if v else '待验证|—|'
 lines.append(f"|{['−Y','+X'][i]}|{i+1}|{rb[k]['affine']['hz']:.4f}|"+end)
lines+=['','按两方向主导参与量配对。瑞利值采用 SolidWorks 水平静位移场投影至 CCX 网格后计算 √(|aᵀMu|/uᵀMu)/(2π)，含集中质量。两路线网格、接合刚度和插值不同，结果不作为同一离散模型的严格上下界。','','## 复核边界','', '四筋 AP214 复读与 45 体逐一包围盒、体积核对'+('通过。' if geom else '待完成。'),'','为分离侧筋影响，从六筋细网格去除体 5、6 及孤立节点，保留其余连接。146366 个节点、536146 个 C3D4 单元，12 个假定刚性支承区。光学系统 5 kg、伺服 2×2.8 kg、屏幕 2.5 kg、机械臂 2×18.7 kg。有效质量由 FRD 振型按一致质量和远程点质量积分。','', 'LC1 每侧 15.25 + 8.13 kg，重力 −Z 9.81 m/s²。LC2 每侧 12.2 + 6.5 kg，另加 −Y 2.94 m/s²。沿用六筋材料，V8_29 在比较模型中按 7075，制造清单为 6061。刚性滑台、全局接合和假定地脚用于方案比较。未覆盖实际地脚柔度、局部焊缝、失稳、疲劳或动态制动，未复跑 LC3/4。不得据此发图下料。','','## 三项门禁','']
lines += ['- '+k+'　'+{True:'通过',False:'不通过',None:'待验证'}[v] for k,v in gates.items()]
lines+=['','## 依据','', '六筋数据来自上级 Results 下 LC1、LC2 的 material_fos.json 和 optical_nodes.json，以及 OpenFEA/fine/modes.json 和 OpenFEA/ray.json。四筋见本目录 execution.log、FG_*、fine、step_check.json、ray.json 与 FEA_4Gusset_Mode1.png，以实际存在的文件为准。']
print('\n'.join(lines))
files=[p for p in P('.').rglob('*') if p.suffix.lower() in ('.out','.step','.png','.frd','.inp','.dat','.log','.bas') and p.is_file()]
data=dict(static_six=old,static_four=new,modes_six=base,modes_four=m,rayleigh_six=rb,rayleigh_four=r,geometry_match=geom,gates=gates,can_freeze=passed,sha256={str(p):sha(p) for p in files})
P('V8_FEA_4Gusset_Results.json').write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf8')
P('V8_FEA_4Gusset_Report.md').write_text('\n'.join(lines)+'\n',encoding='utf8')
if passed and '--release' in sys.argv:P('gates_passed.txt').write_text(sha('V8_FEA_4Gusset_Results.json'))
