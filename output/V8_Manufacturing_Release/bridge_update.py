from pathlib import Path as P
import re,shutil
src=P('../../mcp_server/McpBridgeDispatcher.bas')
backup=P('Audit/McpBridgeDispatcher_before_rev2.bas')
if not backup.exists():shutil.copyfile(src,backup)
s=backup.read_text(encoding='ascii')
stage=str(P('_staging').resolve())+'\\'
s=s.replace('Private Const FEA As',f'Private Const STAGING As String = "{stage}"\nPrivate Const FEA As')
s=s.replace('    Set doc = sw.ActiveDoc\n    If doc Is Nothing Then Err.Raise 4401', '''    Dim activeRoot As String
    If operation = "run_macro" And matches(0).SubMatches(5) = "McpBridgeDispatcher.swp" And matches(0).SubMatches(6) = "McpBridgeDispatcher" And matches(0).SubMatches(7) = "AuditStagingV8" Then
        Set doc = AuditStagingV8(sw, fso, taskId)
        GoTo BuildReply
    End If
    Set doc = sw.ActiveDoc
    If doc Is Nothing Then Err.Raise 4401''',1)
s=s.replace('            If StrComp(doc.GetPathName(), FEA & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) <> 0 Then Err.Raise 4401, , "FEA copy required"','''            activeRoot = WorkRootFor(fso, doc.GetPathName())
            If StrComp(doc.GetPathName(), activeRoot & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) <> 0 Then Err.Raise 4401, , "Wrong assembly"
            If operation = "run_v8_modal" And activeRoot <> FEA Then Err.Raise 4401, , "FEA only"''')
s=s.replace('arg = FEA & matches','arg = activeRoot & matches').replace('AssertWorkFile fso, arg','AssertWorkFile fso, arg, activeRoot').replace('    payload = Header(taskId, operation, "ok")','BuildReply:\n    payload = Header(taskId, operation, "ok")')
s=s.replace('    AssertWorkFile fso, doc.GetPathName()', '    Dim requiredRoot As String\n    requiredRoot = WorkRootFor(fso, doc.GetPathName())\n    AssertWorkFile fso, doc.GetPathName(), requiredRoot')
for item in ['CStr(deps(i))','component.GetPathName()','loaded.GetPathName()']:
 s=s.replace('AssertWorkFile fso, '+item,'AssertWorkFile fso, '+item+', requiredRoot')
s=s[:s.index('Private Sub AssertWorkFile')]+P('Audit/NativeEntry.vba').read_text(encoding='utf-8-sig')+'\n'+s[s.index('Private Sub AssertLocalTree'):]
assert 'Set doc = AuditStagingV8' in s and 'arg = activeRoot' in s and 'workRoot = FEA' not in s
assert len(re.findall(r'^(?:Public|Private) (?:Sub|Function) ',s,re.M))==len(re.findall(r'^End (?:Sub|Function)',s,re.M))
assert max(map(len,s.splitlines()))<1024
assert stage.lower().endswith('v8_manufacturing_release\\_staging\\')
for path in [P('_staging/Dual_Column_BackToBack_V8.SLDASM'),*P('_staging/Parts').glob('*.SLDPRT')]:
 assert not path.stat().st_file_attributes & 1024 and path.stat().st_nlink==1
assert P('_staging/Dual_Column_BackToBack_V8.SLDASM').read_bytes()==P('../solidworks_fixed_column_V8/Dual_Column_BackToBack_V8.SLDASM').read_bytes()
q=P('Audit/before_native.SLDASM')
if not q.exists():shutil.copyfile('_staging/Dual_Column_BackToBack_V8.SLDASM',q)
src.write_text(s,encoding='ascii',newline='\r\n')
print('MCP BAS',src.resolve(),len(s.splitlines()),'lines, source checks only')
