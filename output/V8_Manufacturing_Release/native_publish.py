from native_review import *
from zipfile import ZipFile,ZIP_DEFLATED
sys.path.insert(0,'_libs')
import openpyxl
receipt=json.loads(P('../../mcp_server/mcp_bridge/outbox/result.json').read_text(encoding='utf-8-sig'))
assert receipt['id']==uid and receipt['state']=='ok' and receipt['needs_rebuild']==0
(a/'Native_receipt.json').write_text(json.dumps(receipt,indent=2))
pre=a/'before_native_docs'
pre.mkdir(exist_ok=True)
def replacefile(f,b):
 back=pre/f.name
 if not back.exists():shutil.copyfile(f,back)
 f.write_bytes(b)
 shutil.copyfile(f,g/f.name)
 assert sha(f)==sha(g/f.name)
f=a/'Interference_V8.txt'
raw=(pre/f.name).read_text(encoding='utf-8-sig')
assert uid in raw
msg="""V8 制造修订 2｜SolidWorks 2024 原生检查通过，限框架询价，严禁下料
2026-12-22，MCP 任务 """+uid+"""
62 个引用均重定向至制造副本 _staging\\Parts。原装配 83 实例，打开错误 0，警告 0。对照 8 组共 664 条实例路径、数量与压缩记录，未发现缺失、越界或非预期压缩。62 个零件哈希与原制造版一致。历史 795 项 SHA-256、修改时间、只读属性差异 0。
revision=0 为原版，revision=1 为方案 A 临时压缩 SideL / SideR。Travel 另外压缩面板锁销。强制重建后逐态执行实体干涉检查，包含隐藏实体，不将面接触计为干涉。无正体积干涉对。仅覆盖所列离散配置和已建模几何，未验证连续运动、未建模附件、实际抱闸电机或四筋承载。
结束时恢复原版中位，needs_rebuild=0，dirty=true。未保存临时压缩状态。详细状态记录见 _staging/Audit/Native_"""+uid+""".txt。

"""
replacefile(f,(msg+raw[raw.index('NATIVE RUN '+uid):]+'\n上轮独立检查归档见 Audit/Interference_V8_before_R2.txt。\n').encode('utf8'))
f=P('V8_外协发图说明_2.md')
txt=f.read_text(encoding='utf8').replace('原生签核待执行。','2026-12-22 已完成 SolidWorks 原生引用与干涉核验，原版与临时压缩两侧筋版各四态均为 0 对干涉。未将压缩状态另存为新总装。仅覆盖已建模几何及离散姿态。').replace('完成原生引用与干涉、四筋受力校核','完成四筋受力校核')
replacefile(f,txt.encode('utf8'))
f=P('V8_Manufacturing_BOM_2.xlsx')
with ZipFile(f) as src: data={i:src.read(i) for i in src.namelist()}
key='xl/worksheets/sheet3.xml'
import html; s=re.sub(r'&#[0-9]+;',lambda m:html.unescape(m[0]),data[key].decode())
import re,html,io
s,n=re.subn(r'方案 A 已取消两侧筋。原总装仍为 83 实例，修订版预计 81 实例。原生四态检查待执行。','原生检查通过。原版 83、方案 A 临时压缩后 81，Travel 各少一销。八组干涉均为 0。',html.unescape(s) if '&amp;' not in s and '&lt;' not in s else s)
assert n==1
data[key]=s.encode()
buf=io.BytesIO()
with ZipFile(buf,'w',ZIP_DEFLATED) as z:
 for k,val in data.items():z.writestr(k,val)
wb=openpyxl.load_workbook(io.BytesIO(buf.getvalue()),data_only=True)
assert abs(wb.worksheets[0]['I35'].value-267.87526)<1e-4
assert '原生检查通过' in wb.worksheets[2]['A35'].value
replacefile(f,buf.getvalue())
h=g/'Gemini交接说明.md'
if not (pre/h.name).exists():shutil.copyfile(h,pre/h.name)
h.write_text(h.read_text(encoding='utf8').replace('原生检查待重新加载桥接宏后执行，上一轮 83 件独立检查不能代替本轮原生验证。','2026-12-22 SolidWorks 已完成原版和临时压缩两侧筋版各四态原生核验。8 组均为 0 对实体干涉。未保存压缩变更。结果仅覆盖当前模型，不能替代修改后的四筋结构强度复核、实际抱闸机型与管线验证。'),encoding='utf8')
print('Gemini updated',list(i.name for i in g.iterdir()))

