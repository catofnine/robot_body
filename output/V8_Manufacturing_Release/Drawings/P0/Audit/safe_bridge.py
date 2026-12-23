from pathlib import Path as P
A=P('Audit')
s=(A/'P0Bridge.bas').read_text('ascii')
s=s[:s.index('Private Sub ScanAll')] + s[s.index('Private Function PlanText'):]
s=s.replace('        Case "InspectParts"\n            ScanAll\n','').replace('STAGING & "Parts_4G\\','job & "Source_RO\\').replace('P0Bridge','P0ReadOnly').replace('ListenP0','ListenDraw').replace('listener.log','readonly.log')
s=s.replace('    Set m=sw.GetOpenDocumentByName(p)','    If (fs.GetFile(p).Attributes And 1) = 0 Then Err.Raise 4202, , "Read-only source required"\n    Set m=sw.GetOpenDocumentByName(p)')
s=s.replace('    fmt.TypeFaceName="Microsoft YaHei"','    fmt.TypeFaceName="SimHei"').replace('    TraceP "errors " & cnt','    TraceP "errors " & cnt\n    Check cnt=0,"Incomplete sheet"')
s=s.replace('    SaveP d,job & "Audit\\" & outputName & ".pdf"','    On Error Resume Next\n    SaveP d,job & "Audit\\SW_Check\\" & outputName & ".pdf"\n    If Err.Number<>0 Then TraceP "Preview unavailable " & stem\n    Err.Clear\n    On Error GoTo fatal')
s=s.replace('    Set sk=d.SketchManager','    Set sk=d.SketchManager').replace('    d.ClearSelection2 True\n    d.EditRebuild3','    d.ClearSelection2 True\n    d.EditRebuild3')
s=s.replace('    sw.CloseDoc d.GetTitle\n    Exit Sub','    sw.CloseDoc d.GetTitle\n    TraceP "DONE " & stem\n    Exit Sub')
s=s.replace('    phase="Render completed"','    phase="Render completed"')
(A/'P0ReadOnly.bas').write_text(s,'ascii')
(A/'SW_Check').mkdir(exist_ok=True)
(A/'readonly_client.py').write_text((A/'p0client.py').read_text().replace('P0Bridge','P0ReadOnly').replace('listener.log','readonly.log'))

