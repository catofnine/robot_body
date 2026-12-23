from stage import *
import re
d=P('To_Gemini_4G')
a=P('Audit')
st=P('_staging')
asm=st/'Dual_Column_BackToBack_V8_4Gusset.SLDASM'
receipt=a/'4g_89b05647-65a6-46fb-b548-6f5166f11a65.json'
pair=json.loads(receipt.read_text())
r=pair['result']
assert r['id']==pair['request']['id'] and r['state']=='ok' and r['needs_rebuild']==0 and P(r['document_path'])==asm.resolve()
assert sha(asm)=='674895AB2D1785CED08669C57D49B0A23B7DF7D42D3A1964598A666E79434EB2'
assert sha(st/'Dual_Column_BackToBack_V8.SLDASM')=='59B459C4A0BD4A49711D836ED8E7A88B326360C3FCA319C65FF5CEF1ADC1493F'
steps=json.loads((a/'STEP_2_OCCT_Recheck.json').read_text())['steps']
status=json.loads((a/'4g_consistency.json').read_text())['poses']
log=(a/'Interference_V8_4Gusset.txt').read_text('ascii')
assert len(status)==4 and len(steps)==31
allcounts=[]
for cfg,n,k,suppressed in status:
 part=log.split(cfg+' revision=1\n')[-1].split(cfg+' revision=1 active=')[0]
 items=re.findall(r'^(.+?) state=(\d+) (.+)$',part,re.M)
 assert len(items)==83 and all(P(p).parent==(st/'Parts_4G').resolve() for _,_,p in items)
 counts=collections.Counter(P(p).stem for _,t,p in items if t=='2')
 assert len(counts)==k and sum(counts.values())==n
 assert sum(counts[row['part']] for row in steps)==35
 assert all(counts[row['part']]==row['qty'] for row in steps)
 allcounts.append(counts)
with (a/'STEP_2_vs_4G.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f)
 w.writerow(['自制件代号','工艺组','STEP_2 数量','最低','中位','最高','Travel','总净重 kg','AP214 相对路径','原生零件 SHA256','STEP SHA256','核验'])
 for row in steps:
  w.writerow([row['part'],row['group'],row['qty'],*(c[row['part']] for c in allcounts),round(row['kg'],8),row['file'],row['native_v8_sha256'],row['sha256'],'通过'])
summary=f"""# 四筋制造总装复核 · 2026-12-22

三项计算门禁已通过。SolidWorks 2024 在另存后重开，四态原生干涉均为 0 对。仅限框架询价，严禁下料。

|配置|活动实例|活动种类|压缩项|干涉对数|
|---|---:|---:|---|---:|
"""
for cfg,n,k,disabled in status:
 summary+=f"|{cfg}|{n}|{k}|左右侧筋"+("及面板锁销" if n==80 else "")+"|0|\n"
summary+=f"""
- 任务 {r['id']} 通过项目本地 robot_cad FastMCP 进程内接口调用 FGRelease.FreezeFour。原生另存及重开均无错误和警告。强制重建后没有待重建项。检查包含隐藏实体，排除重合接触。限四个离散姿态。
- 核验 4 × 83 条实例状态及引用路径。新增文件 {asm} 引用 _staging/Parts_4G 下 62 个与历史 V8 按 SHA-256 逐项一致的 SLDPRT。请连同该文件夹保留。原暂存 Parts 的 62 个文件与历史版哈希不同，原因待确认，原样保留，未用作固化来源。
- 总装 SHA-256 为 {sha(asm)}。只读重开后切换配置并重建，回执 dirty=true，needs_rebuild=0。留在中位配置，没有再保存。签核对应已落盘的文件。
- STEP_2 共 31 种、35 件，按 OCCT 体积与规定密度合计 267.8753 kg。每态均逐一核对自制件代号和数量。31 个 STEP 与 V8 归档逐件同哈希，实体复读有效，体积与包围盒匹配。未对原生模型与 STEP 逐面比对。
- V1–V8 历史文件 795 项，SHA-256、修改时间和只读属性差异均为 0。没有对源文件设置或重设属性。
"""
(a/'4G_签核摘要.md').write_text(summary,encoding='utf8')
docs=[asm,P('V8_外协发图说明_2_2.md'),receipt,st/'FGRelease.bas',*(a/p for p in ['4G_签核摘要.md','Interference_V8_4Gusset.txt','FourGusset_Save.log','4g_consistency.json','STEP_2_vs_4G.csv','STEP_2_OCCT_Recheck.csv','Parts_4G.csv','4g_before.json','4g_after.json']),*(st/'Parts_4G').glob('V8*.SLDPRT'),*P('STEP_2').rglob('*.step')]
(a/'SHA256_4G.txt').write_text(''.join(sha(p)+'  '+str(p)+'\n' for p in sorted(docs)),encoding='utf8')
for line in (a/'SHA256_4G.txt').read_text(encoding='utf8').splitlines():
 h,path=line.split('  ',1)
 assert sha(P(path))==h
for p in [receipt,a/'4G_签核摘要.md',a/'STEP_2_vs_4G.csv',a/'SHA256_4G.txt']:
 shutil.copyfile(p,d/p.name)
print(summary)
print('SHA256 release verified',len(docs))
