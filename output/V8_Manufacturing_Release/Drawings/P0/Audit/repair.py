from pathlib import Path as P
A=P('Audit')
p=A/'safe_bridge.py'
s=p.read_text('utf8').replace('Check (fs.GetFile(p).Attributes And 1)=1,"Read-only source required"','If (fs.GetFile(p).Attributes And 1) = 0 Then Err.Raise 4202, , "Read-only source required"')
p.write_text(s,'utf8')
exec(s)
p=A/'P0ReadOnly.bas'
s=p.read_text('ascii').replace('    running = True',r'''    Dim busyPath As String, pendingPath As String, jobFile As Object, raw As String
    busyPath = folder & "inbox\processing.json"
    pendingPath = folder & "inbox\task.json"
    If fs.FileExists(busyPath) And Not fs.FileExists(pendingPath) Then
        Set jobFile = fs.OpenTextFile(busyPath, 1)
        raw = jobFile.ReadAll
        jobFile.Close
        If InStr(raw, "3f823b6e-27af-4478-9996-8bba23e0681c") > 0 And InStr(raw, "P0ReadOnly") > 0 And InStr(raw, "DrawParts") > 0 Then
            Name busyPath As pendingPath
            TraceP "Resume interrupted request"
        End If
    End If
    running = True''')
s=s.replace('    Set m=sw.GetOpenDocumentByName(p)','    Set m=sw.GetOpenDocumentByName(p)\n    If Not m Is Nothing Then Err.Raise 4202, , "Already open"')
s=s.replace('    TraceP "DONE " & stem','    sw.CloseDoc m.GetTitle\n    TraceP "DONE " & stem')
p.write_text(s,'ascii')
