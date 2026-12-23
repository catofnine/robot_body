from pathlib import Path as P
p=P('FGAudit.bas')
s=p.read_text('ascii')
s=s.replace('Private running As Boolean','Private running As Boolean\nPrivate manufacturing As Boolean')
s=s.replace('        Case "FreezeFour"\n            FreezeFour','        Case "FreezeFour"\n            manufacturing=True\n            FreezeFour\n            manufacturing=False')
s=s.replace('        Case "StartCases"\n            StartCases','        Case "StartCases"\n            manufacturing=False\n            StartCases')
s=s.replace('    WriteLine job & "execution.log", Format$(Now, "yyyy-mm-dd hh:nn:ss") & " " & message',r'''    Dim fileName As String
    fileName=job & "execution.log"
    If manufacturing Then fileName="E:\research\robot_body\output\V8_Manufacturing_Release\Audit\FourGusset_Save.log"
    WriteLine fileName, Format$(Now, "yyyy-mm-dd hh:nn:ss") & " " & message''')
s=s.replace('    If Not doc Is Nothing Then\n        If StrComp(doc.GetPathName,dst','''    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,STAGING & baseFile,vbTextCompare)=0 Then Set doc=Nothing
    End If
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,dst''')
s=s.replace('    CheckDeps src, STAGING','    CheckDeps src, STAGING\n    Log "SOURCE " & src')
s=s.replace('        Check e=0 And Not doc Is Nothing, "Open original failed"','''        Log "OPEN temp " & e & " w=" & w
        Check e=0 And Not doc Is Nothing, "Open original failed"
        Check StrComp(doc.GetPathName,tmp,vbTextCompare)=0,"Wrong source"
        Check StrComp(sw.ActiveDoc.GetPathName,tmp,vbTextCompare)=0,"Wrong source focus"''')
s=s.replace('            Check (doc.ShowConfiguration2(CStr(cfg))<>False), "Failed to switch"','''            Log "SET " & cfg
            If doc.ConfigurationManager.ActiveConfiguration.Name<>CStr(cfg) Then doc.ShowConfiguration2 CStr(cfg)
            Check doc.ConfigurationManager.ActiveConfiguration.Name=CStr(cfg),"Failed to switch"''')
s=s.replace('Check (doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid")<>False), "Final config"','If doc.ConfigurationManager.ActiveConfiguration.Name<>"V8_Arms_Middle_Panel_Mid" Then Check (doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid")<>False), "Final config"')
s=s.replace('    Check hits=0 And w=0,','    Check (hits=0) And (w=0),')
s=s.replace('    If Exists(job & label & "\\solved.txt") Then Exit Sub','    If Exists(job & label & "\\solved.txt") And Exists(job & label & "\\Recovery\\*.LCD") Then Exit Sub')
p.write_text(s,'ascii')
