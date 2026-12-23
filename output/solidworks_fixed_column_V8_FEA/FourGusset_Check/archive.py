import json,re,hashlib
from pathlib import Path as P
def sha(p):
 h=hashlib.sha256()
 with p.open('rb') as r:
  for block in iter(lambda:r.read(2**20),b''):h.update(block)
 return h.hexdigest()
read=lambda p:json.loads(P(p).read_text('utf8'))
data=read('V8_FEA_4Gusset_Results.json')
assert data['can_freeze'] and data['accepted_balance']
native=read('signed_receipt.json')
assert native['state']=='ok' and native['configuration']=='V8_FEA_Idealized' and native['needs_rebuild']==0
trace=P('execution.log').read_text('gbk',errors='replace')
ids=['FG_S1','FG_S2','FG_X2','FG_Y']
if P('FG_Y2').exists():ids[-1]='FG_Y2'
cases={}
files=[P(s) for s in ['FGAudit.bas','signed_receipt.json','Idealized_4G.step','step_check.json','FEA_4Gusset_Mode1.png','execution.log','fine/v8.inp','fine/v8.dat','fine/v8.frd','fine/solve.log','fine/modes.json','fine/mesh.npz','post.py','submesh.py','verified.py','balance.py','ray.json','balance.json']]
for i,k in enumerate(ids):
 s=trace.split('STUDY CREATED '+k+' config=V8_FEA_Idealized')[-1].split('STUDY CREATED')[0]
 mats=[m.split(' MATERIAL ')[1] for m in s.splitlines() if ' MATERIAL ' in m]
 masses=[m.split(' MASS ')[1] for m in s.splitlines() if re.search(r'\d\d:\d\d:\d\d MASS ',m)]
 assert len(mats)==45 and len(masses)==(8 if i<2 else 6)
 assert 'FIXED support_faces=12' in s and 'CONTACT type=1' in s and 'GEOMETRY active=45 gussets=4' in s
 mesh=re.search(r'MESH '+k+r' code=0 nodes=(\d+) elements=(\d+)',s)
 assert 'SOLVER '+k+' code=0' in s and mesh
 cases[k]=dict(materials=mats,masses=masses,nodes=int(mesh[1]),elements=int(mesh[2]),gravity=re.search(r'GRAVITY (.+)',s)[1])
 for ext in ('OUT','GEN','LCD','STE'):
  files.append(next(P(k,'Recovery').glob('*.'+ext)))
 if i<2:files.extend([P(k,'material_fos.json'),P(k,'optical_nodes.json')])
data.update(native_run=native,load_cases=cases)
data['sha256'].update({str(p):sha(p) for p in files})
data['ray_error_pct']={k:100*(data['rayleigh_four'][k]['affine']['hz']/data['modes_four'][i]['hz']-1) for i,k in enumerate('YX')}
data['limits']=['Bonded, 12 assumed anchors, idealized slider links','V8_29 follows six-gusset 7075 comparison model; manufacturing specifies 6061','Not a release for cutting']
p=P('V8_FEA_4Gusset_Results.json')
p.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf8')
md=P('V8_FEA_4Gusset_Report.md')
body=md.read_text('utf8').split('## 原始文件索引')[0].rstrip()
body+='\n\n## 原始文件索引\n\n'
body+='MCP 求解任务 '+native['id']+'，配置 V8_FEA_Idealized。四个有效工况均有 45 个材料记录、12 处固定面、全局接合、独立求解日志及反力校验。\n\n'
for name,k in zip(['LC1','LC2','+X 1g','−Y 1g'],ids):
 body+=f"- {name} 使用 [{k}/Recovery]({k}/Recovery/) 的 OUT、GEN、LCD 和 STE，{cases[k]['nodes']} 节点，{cases[k]['elements']} 单元。\n"
body+='\nFG_X 仅返回成功码，缺少完整求解文件，弃用。初始反向算例仅供排障。瑞利法采用 14 邻点加权仿射插值，共用 CCX 质量积分，独立性限于静位移场。原 Gmsh 网格曾报告畸形单元警告，不能以本轮比较替代收敛性试验。六阶参与量不代表完整频谱。\n'
body+='\n[四筋 AP214](Idealized_4G.step) · [一阶振型](FEA_4Gusset_Mode1.png) · [详细结果与输入哈希](V8_FEA_4Gusset_Results.json)\n'
md.write_text(body,encoding='utf8')
P('gates_passed.txt').write_text(sha(p))
print('Verified',ids,'data',sha(p))
