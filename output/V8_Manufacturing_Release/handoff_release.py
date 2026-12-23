from stage import *
base=P('V8_外协发图说明_2_2.md')
src=base.read_text(encoding='utf8')
mark='## 本次制造文件复读'
src=src.split(mark)[0].rstrip()
a=P('Audit')
if not (P('_staging')/'Dual_Column_BackToBack_V8_4Gusset.SLDASM').exists():
 src+='''

## 本次制造文件复读

- [31 种 STEP 复读表](Audit/STEP_2_OCCT_Recheck.csv)按零件号和数量核对。31 个 AP214 文件均与 V8 归档及暂存 STEP 同哈希。使用 dsh-cad 的 occt.ts 内核复读，实体有效且体积为正，包围盒和体积与原清单一致。A 组 7 件、B 组 17 件、C 组 11 件。
- 旧 [临时压缩检查](Audit/Interference_V8.txt) 四个配置中的自制件均与 STEP_2 数量相符。旧记录不代表新装配的重开检查。正式干涉记录待生成。
- 现场 _staging/Parts 的 62 个原生文件与 V8 归档不同，差异原因及几何影响未确认，不以其作为新总装的签核来源。现场文件保留不动。[独立副本对照表](Audit/Parts_4G.csv)记录现场及 _staging/Parts_4G 的 SHA-256，后者 62 种全部与原始 V8 归档相同。正式另存后仅允许引用 Parts_4G。
- [本次历史基线结果](Audit/4g_after.json)与首次仿真前记录一致。核验范围为 795 个文件的 SHA-256、修改时间及只读属性。
'''
 base.write_text(src,encoding='utf8')
dest=P('To_Gemini_4G')
dest.mkdir(exist_ok=True)
for x in [base,a/'STEP_2_OCCT_Recheck.csv',a/'Parts_4G.csv',a/'Interference_V8.txt',a/'Interference_V8_4Gusset.txt',a/'4g_consistency.json']:
 if x.is_file():shutil.copyfile(x,dest/x.name)
ok=(dest/'Interference_V8_4Gusset.txt').exists() and len(json.loads((dest/'4g_consistency.json').read_text())['poses'])==4
text='# V8 四筋制造复核\n\n'+('四态重开核验见 Interference_V8_4Gusset.txt。' if ok else '仍待另存与重开检查。Interference_V8.txt 是此前临时压缩的记录。不得将其作为正式四筋总装签核凭证。')+'\n\n请将本文件夹与仿真目录 FourGusset_Check/To_Gemini 的复核文件一同审核。仅限框架询价，禁止下料。\n'
(dest/'制造交接说明.md').write_text(text,encoding='utf8')
print(text)
