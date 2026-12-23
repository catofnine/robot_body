from pathlib import Path as P
s=P('FourRunner.bas').read_text().replace('FourRunner','FourPose')
a=s.index('            If Not c.IsSuppressed Then e')
b=s.index('            n = n + 1',a)
s=s[:a]+'''            SuppressOne c
'''+s[b:]
s=s.replace('                    e=c.SetSuppression2(0)\n                    Check c.IsSuppressed,"Suppression failed"','                    SuppressOne c')
s=s.replace('        If Not c.IsSuppressed Then','        If c.GetSuppression <> 0 Then')
s=s.replace('Private Sub CheckFour()', '''Private Sub SuppressOne(ByVal item As Object)
    Dim rc As Long, ok As Boolean, partName As String
    partName=item.Name2
    Log "START " & partName & " state=" & item.GetSuppression() & " suppressed=" & item.IsSuppressed()
    doc.ClearSelection2 True
    If item.GetSuppression() <> 0 Then
        rc=item.SetSuppression2(0)
        Log "CHANGE " & partName & " return=" & rc & " state=" & item.GetSuppression()
        If item.GetSuppression() <> 0 Then
            doc.ClearSelection2 True
            ok=item.Select4(False,Nothing,False)
            Check ok, "Cannot select " & partName
            ok=doc.EditSuppress2()
            Log "EDIT " & partName & " return=" & ok & " state=" & item.GetSuppression()
            doc.ClearSelection2 True
        End If
    End If
    Check item.GetSuppression()=0,"Cannot suppress " & partName & " state=" & item.GetSuppression()
End Sub
Private Sub CheckFour()''')
P('FourPose.bas').write_text(s,encoding='ascii')
