Private Function WorkRootFor(ByVal fso As Object, ByVal path As String) As String
    Dim p As String
    p = fso.GetAbsolutePathName(path)
    If InStr(3, p, ":") > 0 Then Err.Raise 4401, , "Unsupported path"
    If StrComp(Left$(p, Len(FEA)), FEA, vbTextCompare) = 0 Then
        WorkRootFor = FEA
    ElseIf StrComp(Left$(p, Len(STAGING)), STAGING, vbTextCompare) = 0 Then
        WorkRootFor = STAGING
    Else
        Err.Raise 4401, , "Outside permitted roots: " & p
    End If
End Function

Private Sub AssertWorkFile(ByVal fso As Object, ByVal filePath As String, ByVal requiredRoot As String)
    Dim fullPath As String
    fullPath = fso.GetAbsolutePathName(filePath)
    If WorkRootFor(fso, fullPath) <> requiredRoot Then Err.Raise 4401, , "Cross-root reference: " & fullPath
    If Not fso.FileExists(fullPath) Then Err.Raise 4401, , "Missing: " & fullPath
    AssertLocalTree fso, fullPath
End Sub

Private Sub CheckClosedRefs(ByVal sw As Object, ByVal fs As Object, ByVal assemblyPath As String, ByVal repair As Boolean, ByVal h As Integer)
    Dim deps As Variant, i As Long, src As String, dst As String, leaf As String, seen As Object
    Set seen = CreateObject("Scripting.Dictionary")
    seen.CompareMode = 1
    deps = sw.GetDocumentDependencies2(assemblyPath, False, False, False)
    If Not IsArray(deps) Then Err.Raise 4401, , "No closed assembly dependency list"
    If (UBound(deps) - LBound(deps) + 1) Mod 2 <> 0 Then Err.Raise 4401, , "Invalid dependency pairs"
    For i = LBound(deps) + 1 To UBound(deps) Step 2
        src = CStr(deps(i))
        leaf = fs.GetFileName(src)
        If LCase$(Left$(leaf, 3)) <> "v8_" Or LCase$(Right$(leaf, 7)) <> ".sldprt" Then Err.Raise 4401, , "Unexpected reference " & src
        dst = STAGING & "Parts\" & leaf
        AssertWorkFile fs, dst, STAGING
        If StrComp(src, dst, vbTextCompare) <> 0 Then
            If Not repair Then Err.Raise 4401, , "Unresolved document path " & src
            If Not seen.Exists(leaf) Then
                Print #h, "REDIRECT " & src & " -> " & dst
                If Not sw.ReplaceReferencedDocument(assemblyPath, src, dst) Then Err.Raise 4401, , "Redirect failed " & leaf
            End If
        End If
        seen(leaf) = True
    Next
    If seen.Count <> 62 Then Err.Raise 4401, , "Expected 62 distinct part references, got " & seen.Count
End Sub

Private Function AuditStagingV8(ByVal sw As Object, ByVal fs As Object, ByVal requestId As String) As Object
    Dim h As Integer, target As String, tracePath As String, why As String, model As Object, cfg As Variant
    Dim e As Long, warn As Long, pass As Long, comp As Variant, c As Object, rc As Long, previous As String
    Dim count As Long, logOpen As Boolean, totalHits As Long, report As String, summary As String
    On Error GoTo Failed
    target = STAGING & "Dual_Column_BackToBack_V8.SLDASM"
    AssertWorkFile fs, target, STAGING
    If sw.GetDocumentCount <> 0 Then Err.Raise 4401, , "Close all SolidWorks documents before staging audit"
    tracePath = STAGING & "Audit\Native_" & requestId & ".txt"
    AssertLocalTree fs, tracePath
    If fs.FileExists(tracePath) Then Err.Raise 4401, , "Duplicate audit ID"
    h = FreeFile
    Open tracePath For Output As #h
    logOpen = True
    Print #h, "BEGIN " & requestId & " " & CStr(Now)
    CheckClosedRefs sw, fs, target, True, h
    CheckClosedRefs sw, fs, target, False, h
    Set model = sw.OpenDoc6(target, 2, 3, "V8_Arms_Middle_Panel_Mid", e, warn)
    Print #h, "OPEN errors=" & e & " warnings=" & warn
    If model Is Nothing Or e <> 0 Then Err.Raise 4401, , "Open failed " & e
    If StrComp(model.GetPathName(), target, vbTextCompare) <> 0 Then Err.Raise 4401, , "Wrong assembly"
    AssertIsolatedAssembly fs, model
    previous = model.ConfigurationManager.ActiveConfiguration.Name
    For Each cfg In Array("V8_Arms_Lowest_Panel_Mid", "V8_Arms_Middle_Panel_Mid", "V8_Arms_Highest_Panel_Top", "V8_Interactive_Travel")
        If Not model.ShowConfiguration2(CStr(cfg)) Then Err.Raise 4401, , "Cannot activate " & cfg
        rc = model.ResolveAllLightWeightComponents(False)
        AssertIsolatedAssembly fs, model
        For pass = 0 To 1
            If pass = 1 Then
                count = 0
                For Each comp In model.GetComponents(False)
                    Set c = comp
                    If IsSidePart(fs, c) Then
                        count = count + 1
                        rc = c.SetSuppression2(0)
                        If Not c.IsSuppressed() Then Err.Raise 4401, , "Suppression failed"
                    End If
                Next
                If count <> 2 Then Err.Raise 4401, , "Side pair missing"
            End If
            totalHits = totalHits + AuditPose(fs, model, h, CStr(cfg), pass, summary)
        Next
        For Each comp In model.GetComponents(False)
            Set c = comp
            If IsSidePart(fs, c) Then
                rc = c.SetSuppression2(2)
                If c.IsSuppressed() Then Err.Raise 4401, , "Restore failed"
            End If
        Next
    Next
    If Not model.ShowConfiguration2(previous) Then Err.Raise 4401, , "Restore configuration failed"
    If Not model.ForceRebuild3(False) Then Err.Raise 4401, , "Restore rebuild failed"
    Print #h, "END hits=" & totalHits & " openWarnings=" & warn
    Close #h
    logOpen = False
    report = STAGING & "..\Audit\Interference_V8.txt"
    report = fs.GetAbsolutePathName(report)
    AssertLocalTree fs, report
    h = FreeFile
    Open report For Append As #h
    logOpen = True
    Print #h, "NATIVE RUN " & requestId & " " & CStr(Now) & " details " & tracePath
    Print #h, summary & "TOTAL hits=" & totalHits & " openWarnings=" & warn
    Close #h
    logOpen = False
    If totalHits > 0 Or warn <> 0 Then Err.Raise 4401, , "Native review required, see " & tracePath
    Set AuditStagingV8 = model
    Exit Function
Failed:
    why = Err.Description
    On Error Resume Next
    If logOpen Then
        Print #h, "INCOMPLETE " & why
        Close #h
    End If
    If Not model Is Nothing Then sw.CloseDoc model.GetTitle()
    On Error GoTo 0
    Err.Raise 4401, , why
End Function

Private Function IsSidePart(ByVal fs As Object, ByVal c As Object) As Boolean
    Dim leaf As String
    leaf = LCase$(fs.GetFileName(c.GetPathName()))
    IsSidePart = (leaf = "v8_15_outer_gusset_sidel.sldprt" Or leaf = "v8_15_outer_gusset_sider.sldprt")
End Function

Private Function AuditPose(ByVal fs As Object, ByVal doc As Object, ByVal h As Integer, ByVal cfg As String, ByVal pass As Long, ByRef summary As String) As Long
    Dim obj As Variant, c As Object, ref As Object, leaf As String, seen As Object, active As Long, expected As Boolean
    Dim mgr As Object, results As Variant, hit As Variant, part As Variant, line As String, n As Long, found As Long
    If Not doc.ForceRebuild3(False) Then Err.Raise 4401, , "Rebuild error " & cfg
    If doc.Extension.NeedsRebuild2 <> 0 Then Err.Raise 4401, , "Rebuild pending"
    AssertIsolatedAssembly fs, doc
    If doc.GetComponentCount(False) <> 83 Then Err.Raise 4401, , "Unexpected instance count"
    Set seen = CreateObject("Scripting.Dictionary")
    seen.CompareMode = 1
    Print #h, cfg & " revision=" & pass
    For Each obj In doc.GetComponents(False)
        Set c = obj
        leaf = fs.GetFileName(c.GetPathName())
        If StrComp(c.GetPathName(), STAGING & "Parts\" & leaf, vbTextCompare) <> 0 Then Err.Raise 4401, , "Part path mismatch"
        seen(leaf) = True
        expected = (pass = 1 And IsSidePart(fs, c)) Or (cfg = "V8_Interactive_Travel" And LCase$(leaf) = "v8_31_panel_lock_pin.sldprt")
        Print #h, c.Name2 & " state=" & c.GetSuppression() & " " & c.GetPathName()
        If CBool(c.IsSuppressed()) <> expected Then Err.Raise 4401, , "Suppression mismatch " & leaf
        If Not expected Then
            active = active + 1
            Set ref = c.GetModelDoc2()
            If ref Is Nothing Then Err.Raise 4401, , "Not resolved " & leaf
            If StrComp(ref.GetPathName(), c.GetPathName(), vbTextCompare) <> 0 Then Err.Raise 4401, , "Loaded wrong file"
        End If
    Next
    If seen.Count <> 62 Or active <> 83 - pass * 2 + CInt(cfg = "V8_Interactive_Travel") Then Err.Raise 4401, , "Configuration count mismatch"
    Set mgr = doc.InterferenceDetectionManager
    mgr.TreatCoincidenceAsInterference = False
    mgr.IgnoreHiddenBodies = False
    results = mgr.GetInterferences()
    n = mgr.GetInterferenceCount()
    line = cfg & " revision=" & pass & " active=" & active & " hits=" & n
    Print #h, line
    summary = summary & line & vbCrLf
    If IsArray(results) Then
        For Each hit In results
            line = "CLASH mm3=" & CStr(hit.Volume * 1000000000#)
            For Each part In hit.Components
                line = line & " " & part.Name2
            Next
            Print #h, line
            summary = summary & line & vbCrLf
            found = found + 1
        Next
    End If
    mgr.Done
    If n < 0 Or found <> n Then Err.Raise 4401, , "Incomplete interference list"
    AuditPose = n
End Function
