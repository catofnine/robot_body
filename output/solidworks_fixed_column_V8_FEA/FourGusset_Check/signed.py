from pathlib import Path as P
s=P('FourCalc.bas').read_text('ascii').replace("FourCalc","FGAudit")
s=s.replace('FG_LC1','FG_S1').replace('FG_LC2','FG_S2')
s=s.replace('g.SetGravitationalAcclerationValues Abs(gx), Abs(b2), Abs(gz)','g.SetGravitationalAcclerationValues gx, b2, gz')
s=s.replace('    e = g.GravityEndEdit\n    Check e = 0, "gravity commit " & e\n    g.GetGravitationalAcclerationValues b1, b2, b3\n    Log "GRAVITY "', '''    e = g.GravityEndEdit
    Check e = 0, "gravity commit " & e
    g.GetGravitationalAcclerationValues b1, b2, b3
    Log "GRAVITY "''')
s=s.replace('Log "ALL FOUR SOLVED"','Log "SIGNED SOLVES COMPLETE"')
s=s.replace('Check doc.ShowConfiguration2(CStr(cfg)),','Check (doc.ShowConfiguration2(CStr(cfg))<>False),').replace('Check doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid"),','Check (doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid")<>False),')
s=s.replace('    For i = 1 To 4','    For i = 1 To 2')
s=s.replace('    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"','    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"')
s=s.replace('    If Not doc Is Nothing Then\n        Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "Unexpected open document"','''    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,dst,vbTextCompare)=0 Then
            GoTo InspectSaved
        End If
        Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "Unexpected open document"''')
s=s.replace('    Check Not doc Is Nothing And e=0,"Reopen failed"','InspectSaved:\n    Check Not doc Is Nothing And e=0,"Reopen failed"')
s=s.replace('    If Not Exists(dst) Then','    If Not Exists(dst) Then')
s=s.replace('    If Not doc Is Nothing Then\n        If StrComp(doc.GetPathName,dst', '    If Not doc Is Nothing Then\n        If StrComp(doc.GetPathName,dst')
s=s.replace('        ok=doc.Extension.SaveAs(dst,0,3,Nothing,e,w)','''        ok=doc.Extension.SaveAs(dst,0,3,Nothing,e,w)
        Log "SAVE AS " & CInt(ok) & " errors=" & e & " warnings=" & w''')
P('FGAudit.bas').write_text(s,'ascii')
P('keep.py').write_text(P('capture.py').read_text().replace("['FG_LC1','FG_LC2','FG_X','FG_Y']","['FG_S1','FG_S2']"))
P('verified.py').write_text(P('process.py').read_text().replace("'FG_LC1','FG_LC2'","'FG_S1','FG_S2'"))
P('balance.py').write_text(P('reaction.py').read_text().replace('LC1=','S1=').replace('LC2=','S2=').replace('reactions.json','balance.json'))

