from pathlib import Path as P
s=P('FGAudit.bas').read_text('ascii').replace('For i = 1 To 2\n        ExecuteCase','For i = 1 To 4\n        ExecuteCase').replace('    label = Choose(id, "FG_S1", "FG_S2", "FG_X", "FG_Y")','''    label = Choose(id, "FG_S1", "FG_S2", "FG_X2", "FG_Y")
    If id=4 Then
        If Exists(job & "FG_Y\\solved.txt") And Exists(job & "FG_Y\\Recovery\\*.LCD") And Exists(job & "FG_Y\\Recovery\\*.OUT") Then Exit Sub
        label="FG_Y2"
    End If''')
i=s.index('    e = study.RunAnalysis')
j=s.index('    WriteLine job & label',i)
s=s[:i]+r'''    Dim attempt As Long, generated As Boolean, k As Long
    For attempt=1 To 3
        For k=1 To 15
            DoEvents
            Sleep 200
        Next
        e = study.RunAnalysis
        Log "SOLVER " & label & " code=" & e & " attempt=" & attempt
        Check e = 0, "solver error " & e
        For k=1 To 40
            DoEvents
            Sleep 250
            generated=Exists(job & label & "\*.OUT") Or Exists(job & label & "\Recovery\*.OUT")
            If generated Then Exit For
        Next
        If generated Then Exit For
        Log "NO OUTPUT " & label
    Next
    Check generated, "Missing OUT after retries " & label
'''+s[j:]
P('FGAudit.bas').write_text(s,'ascii')
s=P('keep.py').read_text().replace("['FG_S1','FG_S2']","['FG_S1','FG_S2','FG_X2','FG_Y2']").replace('while time.time()-t<1200:',"""if case=='FG_Y2' and (P('FG_Y')/'solved.txt').exists() and any(P('FG_Y/Recovery').glob('*.LCD')):break
 while time.time()-t<1200:""")
P('keep.py').write_text(s)
s=P('balance.py').read_text().replace(" p=P('FG_'+k)"," p=P('FG_'+k+('2' if k in 'XY' and P('FG_'+k+'2').exists() else ''))")
P('balance.py').write_text(s)
s=P('verified.py').read_text().replace(' if (p/\\\'Recovery\\\')',' if (p/\\\'Recovery\\\')')
s=s.replace(' if (p/\'Recovery\').is_dir(): p=p/\'Recovery\'',""" if Path(str(p)+'2').exists():p=Path(str(p)+'2')\\n if (p/'Recovery').is_dir(): p=p/'Recovery'""")
P('verified.py').write_text(s)
