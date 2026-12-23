from stage import *
a=P('Audit')
f=P('../../mcp_server/McpBridgeDispatcher.bas')
s=f.read_text(encoding='ascii').replace('Attribute VB_Name = "McpBridgeDispatcher"','Attribute VB_Name = "McpBridgeDispatcher1"').replace('matches(0).SubMatches(6) = "McpBridgeDispatcher"','matches(0).SubMatches(6) = "McpBridgeDispatcher1"')
assert s.count('Sub Main()')==1 and s.count('Private Function AuditStagingV8')==1
f.write_text(s,encoding='ascii',newline='\r\n')
old=f.with_suffix('.swp')
q=a/'McpBridgeDispatcher_pre_update.swp'
if not q.exists():shutil.copyfile(old,q)
report=a/'Interference_V8.txt'
prior=a/'Interference_V8_before_R2.txt'
if not prior.exists():shutil.copyfile(report,prior)
if 'R2 NATIVE' not in report.read_text(encoding='utf8'):
 report.write_text("""R2 NATIVE｜原生检查待执行，严禁下料
MCP 分发源码已更新，尚须将新版模块导入 SWP。原版 83 引用、62 种；方案 A 通过临时压缩左右侧筋核查，预期定高 81、Travel 80 个有效实例。原版 Travel 预期 82 个有效实例。核查过程中不保存压缩变更。原生运行日志将追加在本文末尾，revision=0 表示原版，revision=1 表示方案 A。若仅有旧版独立扫描记录，不得判为原生通过。
下列为上轮含两侧筋的独立 OCCT 检查归档，仅供追溯。旧版白名单描述及右筋停发意见已由 R2 替代。

"""+prior.read_text(encoding='utf8'),encoding='utf8')
g=P('To_Gemini_2')
g.mkdir(exist_ok=True)
for p in [P('V8_Manufacturing_BOM_2.xlsx'),P('V8_外协发图说明_2.md'),a/'P0_DIN912.md',report]:
 shutil.copyfile(p,g/p.name)
 assert sha(g/p.name)==sha(p)
(g/'Gemini交接说明.md').write_text("""# V8 第二轮制造复核｜限框架询价，严禁下料

请审核取消左右两侧筋后的四筋方案、DIN 912 剩余截面、带抱闸选型和维护试装。主保持与动态安全制动分开审核。自制件 31 种 35 件，估重 267.875 kg。原生检查待重新加载桥接宏后执行，上一轮 83 件独立检查不能代替本轮原生验证。请列出每个阻断项需补齐的证据。模型链接只在制造包根目录有效。""",encoding='utf8')
(a/'Native_MCP_request.json').write_text(json.dumps(dict(operation='run_macro',macro='McpBridgeDispatcher.swp',module='McpBridgeDispatcher1',procedure='AuditStagingV8'),indent=2))
audit('Audit/rev2_final')
assert (a/'rev2_final.json').read_bytes()==(a/'rev2_pre.json').read_bytes()
print('SHA-256、修改时间、只读属性：795 个，0 差异')
print('方案 A：取消 SideL / SideR，7 件 A 组，整机自制 35 件；原装配保持不变。')
print('M12 余 3 mm，不接受直接改型；M8 余 7 mm，新件几何可行。')
print('下料阻断：MCP 原生两版四态核查、四筋强度复核、带闸电机尾号/接口与动态防坠、维护装配试验、连接承载及长度、5+31 图纸回签。')
