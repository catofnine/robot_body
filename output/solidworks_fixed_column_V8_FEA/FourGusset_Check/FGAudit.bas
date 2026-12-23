Attribute VB_Name = "FGAudit"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc
Private manager As Object
Private study As Object
Private loads As Object
Private activeCase As Long
Private phase As String
Private fixturesOnly As Boolean

Private Const BRIDGE As String = "E:\research\robot_body\mcp_server\mcp_bridge\"
Private Const STAGING As String = "E:\research\robot_body\output\V8_Manufacturing_Release\_staging\"
Private Const FEA As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private Const STEP_AP_PREFERENCE As Long = 75
Private Const ASSEMBLY_DOCUMENT As Long = 2
Private Const SAVE_SILENTLY As Long = 1

Private Const baseFile As String = "Dual_Column_BackToBack_V8.SLDASM"
Private Const job As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\FourGusset_Check\"
Private Declare PtrSafe Sub Sleep Lib "kernel32" (ByVal milliseconds As Long)
Private Const folder As String = "E:\research\robot_body\mcp_server\mcp_bridge\"
Private running As Boolean
Private manufacturing As Boolean

Public Sub ListenFour()
    If running Then Exit Sub
    Dim fs As Object, pulse As Object, nextPulse As Date
    Set fs = CreateObject("Scripting.FileSystemObject")
    On Error GoTo Finish
    running = True
    Do While running And Not fs.FileExists(job & "return_listener.txt")
        DoEvents
        If fs.FileExists(folder & "stop.flag") Then Exit Do
        If Now >= nextPulse Then
            Set pulse = fs.CreateTextFile(folder & "outbox\listener.alive", True)
            pulse.WriteLine CStr(Now)
            pulse.Close
            nextPulse = DateAdd("s", 1, Now)
        End If
        If fs.FileExists(folder & "inbox\task.json") Then
            If Not fs.FileExists(folder & "inbox\processing.json") Then DispatchFour
        End If
        Sleep 200
    Loop
Finish:
    running = False
    On Error Resume Next
    If fs.FileExists(folder & "outbox\listener.alive") Then fs.DeleteFile folder & "outbox\listener.alive"
    If fs.FileExists(job & "return_listener.txt") Then McpInbox.StartListening
End Sub
Private Sub DispatchFour()
    On Error GoTo Failed
    Dim fso As Object, pattern As Object, matches As Object
    Dim pending As String, processing As String, taskId As String, operation As String, payload As String
    Dim exportPath As String, warnings As Long, claimed As Boolean, h As Integer
    pending = BRIDGE & "inbox\task.json"
    processing = BRIDGE & "inbox\processing.json"
    Set fso = CreateObject("Scripting.FileSystemObject")
    If Not fso.FileExists(pending) Then Exit Sub
    If fso.FileExists(processing) Then Exit Sub
    AssertLocalTree fso, pending
    Name pending As processing
    claimed = True
    h = FreeFile
    Open processing For Input Access Read As #h
    If LOF(h) > 4096 Then
        Close #h
        Err.Raise 4401, , "Bridge request too large"
    End If
    payload = Input$(LOF(h), h)
    Close #h
    Set pattern = CreateObject("VBScript.RegExp")
    pattern.Pattern = "^\s*\{\s*""id""\s*:\s*""([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})""\s*,\s*""operation""\s*:\s*""(assembly_status|rebuild|export_step|switch_configuration|run_macro|run_v8_modal)""(\s*,\s*""configuration""\s*:\s*""([A-Za-z0-9_-]+)"")?(\s*,\s*""macro""\s*:\s*""([A-Za-z0-9_-]+\.swp)""\s*,\s*""module""\s*:\s*""([A-Za-z][A-Za-z0-9_]*)""\s*,\s*""procedure""\s*:\s*""([A-Za-z][A-Za-z0-9_]*)"")?\s*\}\s*$"
    Set matches = pattern.Execute(payload)
    If matches.Count <> 1 Then Err.Raise 4401, , "Invalid bridge request format"
    taskId = matches(0).SubMatches(0)
    operation = matches(0).SubMatches(1)
    Set sw=Application.SldWorks
    If operation = "assembly_status" Then
        Set doc=sw.ActiveDoc
    Else
        Check operation="run_macro" And matches(0).SubMatches(5)="McpBridgeDispatcher.swp" And matches(0).SubMatches(6)="FGAudit","Only four-gusset jobs allowed"
        Select Case CStr(matches(0).SubMatches(7))
        Case "StartCases"
            manufacturing=False
            StartCases
        Case "FreezeFour"
            manufacturing=True
            FreezeFour
            manufacturing=False
        Case Else
            Err.Raise 4201, , "Unknown procedure"
        End Select
    End If
    Check Not doc Is Nothing, "No active document"
    Set assy=doc
    payload = Header(taskId, operation, "ok") _
        & ",""solidworks_revision"":" & JsonString(sw.RevisionNumber()) _
        & ",""document_path"":" & JsonString(doc.GetPathName()) _
        & ",""configuration"":" & JsonString(doc.ConfigurationManager.ActiveConfiguration.Name) _
        & ",""configurations"":" & ConfigurationList(doc) _
        & ",""component_count"":" & CStr(assy.GetComponentCount(False)) _
        & ",""needs_rebuild"":" & CStr(doc.Extension.NeedsRebuild2) _
        & ",""dirty"":" & LCase$(CStr(doc.GetSaveFlag()))
    If Len(exportPath) > 0 Then
        payload = payload & ",""step_path"":" & JsonString(exportPath) & ",""export_warnings"":" & CStr(warnings)
    End If
    Publish fso, payload & "}"
    fso.DeleteFile processing
    Exit Sub
Failed:
    Dim message As String
    message = Err.Description
    If claimed Then
        On Error Resume Next
        Err.Clear
        Publish fso, Header(taskId, operation, "error") & ",""message"":" & JsonString(message) & "}"
        If Err.Number = 0 Then fso.DeleteFile processing
    End If
End Sub

Private Sub AssertIsolatedAssembly(ByVal fso As Object, ByVal doc As Object)
    Dim deps As Variant, items As Variant, item As Variant, component As Object, i As Long
    Dim requiredRoot As String
    requiredRoot = WorkRootFor(fso, doc.GetPathName())
    AssertWorkFile fso, doc.GetPathName(), requiredRoot
    deps = doc.Extension.GetDependencies(True, False, False, False, False)
    If Not IsArray(deps) Then deps = doc.GetDependencies2(True, False, False)
    If Not IsArray(deps) Then deps = Application.SldWorks.GetDocumentDependencies2(doc.GetPathName(), True, False, False)
    If IsArray(deps) Then
        If (UBound(deps) - LBound(deps) + 1) Mod 2 <> 0 Then Err.Raise 4401, , "Unexpected dependency list"
        For i = LBound(deps) + 1 To UBound(deps) Step 2
            AssertWorkFile fso, CStr(deps(i)), requiredRoot
        Next
    ElseIf assy.GetComponentCount(False) > 0 Then
        Err.Raise 4401, , "All three dependency queries failed for " & doc.GetPathName()
    End If
    items = doc.GetComponents(False)
    If Not IsArray(items) Then Err.Raise 4401, , "Cannot enumerate assembly instances"
    If UBound(items) - LBound(items) + 1 <> assy.GetComponentCount(False) Then Err.Raise 4401, , "Incomplete instance list"
    If IsArray(items) Then
        For Each item In items
            Set component = item
            AssertWorkFile fso, component.GetPathName(), requiredRoot
            Dim loaded As Object
            Set loaded = component.GetModelDoc2()
            If Not loaded Is Nothing Then AssertWorkFile fso, loaded.GetPathName(), requiredRoot
        Next
    End If
End Sub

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

Private Function IsSidePart(ByVal fs As Object, ByVal c As Object) As Boolean
    Dim leaf As String
    leaf = LCase$(fs.GetFileName(c.GetPathName()))
    leaf=Replace(leaf,"_fg.sldprt",".sldprt")
    IsSidePart = (leaf = "v8_15_outer_gusset_sidel.sldprt" Or leaf = "v8_15_outer_gusset_sider.sldprt")
End Function

Private Function AuditPose(ByVal fs As Object, ByVal doc As Object, ByVal h As Integer, ByVal cfg As String, ByVal pass As Long, ByRef summary As String) As Long
    Dim obj As Variant, c As Object, ref As Object, leaf As String, seen As Object, active As Long, expected As Boolean
    Dim mgr As Object, results As Variant, hit As Variant, part As Variant, line As String, n As Long, found As Long
    If doc.ForceRebuild3(False)=False Then Err.Raise 4401, , "Rebuild error " & cfg
    If doc.Extension.NeedsRebuild2 <> 0 Then Err.Raise 4401, , "Rebuild pending"
    AssertIsolatedAssembly fs, doc
    If assy.GetComponentCount(False) <> 83 Then Err.Raise 4401, , "Unexpected instance count"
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

Private Sub AssertLocalTree(ByVal fso As Object, ByVal filePath As String)
    Dim folder As Object, parent As String
    If fso.FileExists(filePath) Then
        If (fso.GetFile(filePath).Attributes And 1024) <> 0 Then Err.Raise 4401, , "Reparse-point files are unsupported"
    End If
    parent = fso.GetParentFolderName(filePath)
    Do While Len(parent) > 0
        Set folder = fso.GetFolder(parent)
        If (folder.Attributes And 1024) <> 0 Then Err.Raise 4401, , "Redirected directories are unsupported"
        parent = fso.GetParentFolderName(folder.Path)
    Loop
End Sub

Private Sub ExportStep(ByVal sw As Object, ByVal doc As Object, ByVal path As String, ByRef warnings As Long)
    Dim original As Long, errors As Long, restored As Boolean, saved As Boolean, priorRead As Boolean, message As String
    On Error GoTo Failed
    original = sw.GetUserPreferenceIntegerValue(STEP_AP_PREFERENCE)
    priorRead = True
    If sw.SetUserPreferenceIntegerValue(STEP_AP_PREFERENCE, 214)=False Then Err.Raise 4401, , "Cannot select AP214"
    doc.ClearSelection2 True
    saved = doc.Extension.SaveAs(path, 0, SAVE_SILENTLY, Nothing, errors, warnings)
    restored = sw.SetUserPreferenceIntegerValue(STEP_AP_PREFERENCE, original)
    If restored=False Then Err.Raise 4401, , "Cannot restore the STEP export preference"
    If (saved=False) Or errors <> 0 Then Err.Raise 4401, , "STEP export failed, code " & errors
    Exit Sub
Failed:
    message = Err.Description
    On Error Resume Next
    If priorRead And Not restored Then sw.SetUserPreferenceIntegerValue STEP_AP_PREFERENCE, original
    On Error GoTo 0
    Err.Raise 4401, , message
End Sub

Private Function Header(ByVal taskId As String, ByVal operation As String, ByVal state As String) As String
    Header = "{""id"":" & JsonString(taskId) & ",""operation"":" & JsonString(operation) & ",""state"":" & JsonString(state)
End Function

Private Function ConfigurationList(ByVal doc As Object) As String
    Dim names As Variant, item As Variant, values As String
    names = doc.GetConfigurationNames()
    If IsArray(names) Then
        For Each item In names
            If Len(values) > 0 Then values = values & ","
            values = values & JsonString(CStr(item))
        Next
    End If
    ConfigurationList = "[" & values & "]"
End Function

Private Function JsonString(ByVal value As String) As String
    Dim i As Long, c As String, code As Long, encoded As String
    For i = 1 To Len(value)
        c = Mid$(value, i, 1)
        code = AscW(c) And &HFFFF&
        Select Case code
            Case 34, 92: encoded = encoded & Chr$(92) & c
            Case 32 To 126: encoded = encoded & c
            Case Else: encoded = encoded & "\u" & Right$("0000" & Hex$(code), 4)
        End Select
    Next
    JsonString = Chr$(34) & encoded & Chr$(34)
End Function

Private Sub Publish(ByVal fso As Object, ByVal payload As String)
    Dim h As Integer, temporary As String, destination As String
    temporary = BRIDGE & "outbox\result.tmp"
    destination = BRIDGE & "outbox\result.json"
    AssertLocalTree fso, temporary
    AssertLocalTree fso, destination
    h = FreeFile
    Open temporary For Output Access Write As #h
    Print #h, payload
    Close #h
    If fso.FileExists(destination) Then fso.DeleteFile destination
    Name temporary As destination
End Sub

Private Sub StartCases()
    Dim e As Long, w As Long, c As SldWorks.Component2, obj As Variant, n As Long, i As Long, old As Long, ok As Boolean, file As String
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName, STAGING & baseFile, vbTextCompare) = 0 Then
            Set doc = Nothing
        End If
    End If
    If doc Is Nothing Then
        Dim ap As String, refs As Variant, target As String, src As String, fs As Object
        ap=job & "FG_Review.SLDASM"
        Set fs=CreateObject("Scripting.FileSystemObject")
        AssertWorkFile fs,ap,root
        refs=sw.GetDocumentDependencies2(ap,False,False,False)
        For i=LBound(refs)+1 To UBound(refs) Step 2
            src=CStr(refs(i))
            Dim fromFE As String, replaced As Boolean
            If InStr(1,src,job & "Parts\",vbTextCompare)<>1 Then
                Check InStr(1,src,root & "Parts\",vbTextCompare)=1 Or InStr(1,src,STAGING & "Parts\",vbTextCompare)=1,"Unrecognized original " & src
                fromFE=root & "Parts\" & fs.GetFileName(src)
                AssertWorkFile fs,fromFE,root
                target=job & "Parts\" & fs.GetBaseName(src) & "_FG.SLDPRT"
                AssertWorkFile fs,target,root
                replaced=sw.ReplaceReferencedDocument(ap,fromFE,target)
                If Not replaced And StrComp(fromFE,src,vbTextCompare)<>0 Then replaced=sw.ReplaceReferencedDocument(ap,src,target)
                Log "REPLACE " & i & " " & src & " =" & replaced
            End If
        Next
        refs=sw.GetDocumentDependencies2(ap,False,False,False)
        For i=LBound(refs)+1 To UBound(refs) Step 2
            Check InStr(1,CStr(refs(i)),job & "Parts\",vbTextCompare)=1,"Wrong clone ref " & refs(i)
        Next
        Log "CLONE refs=" & (UBound(refs)+1)/2
        Set doc = sw.OpenDoc6(ap, 2, 3, "V8_FEA_Idealized", e, w)
        Log "OPEN e=" & e & " w=" & w
        Check e = 0 And Not doc Is Nothing, "FEA open failed"
    End If
    Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "Wrong FEA doc"
    If StrComp(sw.ActiveDoc.GetPathName,doc.GetPathName,vbTextCompare)<>0 Then Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy = doc
    If doc.ConfigurationManager.ActiveConfiguration.Name <> "V8_FEA_Idealized" Then Check doc.ShowConfiguration2("V8_FEA_Idealized"), "FEA config"
    assy.ResolveAllLightWeightComponents False
    For Each obj In assy.GetComponents(False)
        Set c = obj
        Check InStr(1, c.GetPathName, job & "Parts\", vbTextCompare) = 1, "External component"
        If IsSidePart(CreateObject("Scripting.FileSystemObject"), c) Then
            SuppressOne c
            n = n + 1
        End If
    Next
    Check n = 2, "Expected both side gussets"
    ok=doc.ForceRebuild3(False)
    Log "REBUILD result=" & CInt(ok) & " needs=" & doc.Extension.NeedsRebuild2
    If ok=False Then
        Dim ff As SldWorks.Feature, warn As Boolean, ferr As Long
        Set ff=doc.FirstFeature
        Do Until ff Is Nothing
            ferr=ff.GetErrorCode2(warn)
            If ferr<>0 Then Log "FEATURE " & ff.Name & " code=" & ferr & " warning=" & warn
            Set ff=ff.GetNextFeature
        Loop
        ok=doc.EditRebuild3()
        Log "EDITREBUILD " & CInt(ok)
        Check doc.ForceRebuild3(False)<>False, "Rebuild error"
    End If
    Check doc.Extension.NeedsRebuild2 = 0, "Rebuild pending"
    AssertIsolatedAssembly CreateObject("Scripting.FileSystemObject"), doc
    CheckFour
    file = job & "Idealized_4G.step"
    If Not Exists(file) Then
        ExportStep sw, doc, file, w
        Log "STEP warnings=" & w
    End If
    For i = 1 To 4
        ExecuteCase i, False
    Next
    Log "SIGNED SOLVES COMPLETE"
End Sub

Private Sub CheckDeps(ByVal path As String, ByVal folder As String)
    Dim deps As Variant, i As Long, fs As Object
    Set fs = CreateObject("Scripting.FileSystemObject")
    AssertWorkFile fs, path, folder
    deps = sw.GetDocumentDependencies2(path, False, False, False)
    Check IsArray(deps), "Cannot enumerate references"
    For i = LBound(deps) + 1 To UBound(deps) Step 2
        AssertWorkFile fs, CStr(deps(i)), folder
    Next
End Sub

Private Sub SuppressOne(ByVal item As Object)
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
Private Sub CheckFour()
    Dim obj As Variant, c As SldWorks.Component2, n As Long, g As Long
    Check doc.ConfigurationManager.ActiveConfiguration.Name = "V8_FEA_Idealized", "Incorrect FE configuration"
    For Each obj In assy.GetComponents(False)
        Set c = obj
        If c.GetSuppression <> 0 Then
            Check InStr(c.Name2,"Gusset_Side") = 0, "Side active"
            If InStr(c.Name2,"V8_15_") = 1 Then g = g + 1
            n = n + 1
        End If
    Next
    Log "GEOMETRY active=" & n & " gussets=" & g
    Check n = 45 And g = 4, "Unexpected component counts"
End Sub

Private Sub FreezeFour()
    Dim src As String, dst As String, report As String, fs As Object, c As Object, v As Variant, cfg As Variant
    Dim e As Long, w As Long, n As Long, h As Integer, summary As String, hits As Long, ok As Boolean
    Dim reason As String
    On Error GoTo Failed
    Set sw = Application.SldWorks
    Check Exists(job & "gates_passed.txt"), "FEA gates not passed"
    Set fs = CreateObject("Scripting.FileSystemObject")
    src = STAGING & baseFile
    dst = STAGING & "Dual_Column_BackToBack_V8_4Gusset.SLDASM"
    report = "E:\research\robot_body\output\V8_Manufacturing_Release\Audit\Interference_V8_4Gusset.txt"
    AssertLocalTree fs, report
    AssertLocalTree fs, dst
    Set doc = sw.ActiveDoc
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,STAGING & baseFile,vbTextCompare)=0 Then Set doc=Nothing
    End If
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,dst,vbTextCompare)=0 Then
            GoTo InspectSaved
        End If
        Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "Unexpected open document"
        Check Exists(job & "FG_S2\solved.txt"), "Not completed"
        Set study = Nothing
        Set loads = Nothing
        Set manager = Nothing
        Set assy = Nothing
        sw.CloseDoc doc.GetTitle
        Set doc = Nothing
    End If
    Dim tmp As String
    tmp=STAGING & "FG_Source_Copy.SLDASM"
    CheckDeps src, STAGING
    Log "SOURCE " & src
    If Not Exists(dst) Then
        If Not Exists(tmp) Then fs.CopyFile src,tmp,False
        CheckDeps tmp,STAGING
        Set doc = sw.OpenDoc6(tmp,2,3,"V8_Arms_Middle_Panel_Mid",e,w)
        Log "OPEN temp " & e & " w=" & w
        Check e=0 And Not doc Is Nothing, "Open original failed"
        Check StrComp(doc.GetPathName,tmp,vbTextCompare)=0,"Wrong source"
        Check StrComp(sw.ActiveDoc.GetPathName,tmp,vbTextCompare)=0,"Wrong source focus"
        Set assy=doc
        AssertIsolatedAssembly fs, doc
        Set assy = doc
        For Each cfg In doc.GetConfigurationNames
            Log "SET " & cfg
            If doc.ConfigurationManager.ActiveConfiguration.Name<>CStr(cfg) Then doc.ShowConfiguration2 CStr(cfg)
            Check doc.ConfigurationManager.ActiveConfiguration.Name=CStr(cfg),"Failed to switch"
            assy.ResolveAllLightWeightComponents False
            n=0
            For Each v In assy.GetComponents(False)
                Set c=v
                If IsSidePart(fs,c) Then
                    SuppressOne c
                    n=n+1
                End If
            Next
            Check n=2, "Missing side"
            Check doc.ForceRebuild3(False), "Rebuild failed"
        Next
        If doc.ConfigurationManager.ActiveConfiguration.Name<>"V8_Arms_Middle_Panel_Mid" Then Check (doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid")<>False), "Final config"
        doc.ClearSelection2 True
        ok=doc.Extension.SaveAs(dst,0,3,Nothing,e,w)
        Log "SAVE AS " & CInt(ok) & " errors=" & e & " warnings=" & w
        Check (ok<>False) And (e=0), "SaveAs copy error " & e
        sw.CloseDoc doc.GetTitle
        Set doc=Nothing
    End If
    CheckDeps dst, STAGING
    Set doc=sw.OpenDoc6(dst,2,3,"V8_Arms_Middle_Panel_Mid",e,w)
InspectSaved:
    Check Not doc Is Nothing And e=0,"Reopen failed"
    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"
    Set assy=doc
    h=FreeFile
    Open report For Append As #h
    Print #h,"REOPEN " & dst & " e=" & e & " w=" & w & " " & Now
    For Each cfg In Array("V8_Arms_Lowest_Panel_Mid","V8_Arms_Middle_Panel_Mid","V8_Arms_Highest_Panel_Top","V8_Interactive_Travel")
        Check (doc.ShowConfiguration2(CStr(cfg))<>False), "Reopen switch"
        assy.ResolveAllLightWeightComponents False
        hits=hits+AuditPose(fs,doc,h,CStr(cfg),1,summary)
    Next
    Print #h,"COMPLETE hits=" & hits & " warnings=" & w
    Close #h
    h=0
    Check (hits=0) And (w=0), "Review saved assembly"
    If doc.ConfigurationManager.ActiveConfiguration.Name<>"V8_Arms_Middle_Panel_Mid" Then Check (doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid")<>False), "Final config"
    Exit Sub
Failed:
    reason=Err.Description
    If h<>0 Then Close #h
    Err.Raise 4201, , reason
End Sub
Private Sub ExecuteCase(ByVal id As Long, ByVal solveOnly As Boolean)
    On Error GoTo Failed
    Dim cfg As String, label As String, e As Long, w As Long
    Dim addin As Object, cosmos As Object, simDoc As Object, opts As Object
    Dim c As SldWorks.Component2, face As SldWorks.Face2, k As Variant, cs As Variant
    Dim support(11) As Variant, feet As Variant, noReference As Object
    Dim n As Long, t As Long, opt As Long, s As Long, mateKind As Long
    Dim fLeft As SldWorks.Face2, fRight As SldWorks.Face2, zRef As SldWorks.Face2
    activeCase = id
    label = Choose(id, "FG_S1", "FG_S2", "FG_X2", "FG_Y")
    If id=4 Then
        If Exists(job & "FG_Y\solved.txt") And Exists(job & "FG_Y\Recovery\*.LCD") And Exists(job & "FG_Y\Recovery\*.OUT") Then Exit Sub
        label="FG_Y2"
    End If
    cfg = "V8_FEA_Idealized"
    If Exists(job & label & "\solved.txt") And Exists(job & label & "\Recovery\*.LCD") Then Exit Sub
    phase = "activate " & cfg
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    Check Not doc Is Nothing, "activate isolated clone"
    Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "unexpected CAD path"
    Set assy = doc
    If doc.ConfigurationManager.ActiveConfiguration.Name <> cfg Then doc.ShowConfiguration2 cfg
    Check doc.ConfigurationManager.ActiveConfiguration.Name = cfg, "configuration failed"
    cs = assy.GetComponents(True)
    For Each k In cs
        Set c = k
        Check InStr(1, c.GetPathName, job & "Parts\", vbTextCompare) = 1, "external component " & c.GetPathName
    Next
    Set addin = sw.GetAddInObject("SldWorks.Simulation")
    If addin Is Nothing Then
        e = sw.LoadAddIn("E:\sw\SOLIDWORKS\Simulation\cosworks.dll")
        Set addin = sw.GetAddInObject("SldWorks.Simulation")
    End If
    Check Not addin Is Nothing, "Simulation add-in not available"
    Set cosmos = addin.CosmosWorks
    Set simDoc = cosmos.ActiveDoc
    Set manager = simDoc.StudyManager
    phase = "study " & label
    Set study = Nothing
    For n = 0 To manager.StudyCount - 1
        Set study = manager.GetStudy(n)
        If study.Name = label Then Exit For
        Set study = Nothing
    Next
    If Not study Is Nothing Then
        label=label & "_" & Format$(Now,"hhmmss")
        Set study=Nothing
    End If
    Set study = manager.CreateNewStudy3(label, t, 0, e)
    Check Not study Is Nothing And e = 0, "CreateNewStudy3 code=" & e
    manager.ActiveStudy = manager.StudyCount - 1
    Check study.ConfigurationName = cfg, "wrong study configuration " & study.ConfigurationName
    If Not Exists(job & label) Then
        If Len(Dir$(job & label, vbDirectory)) = 0 Then MkDir job & label
    End If
    Set opts = study.StaticStudyOptions
    opts.UseSoftSpring2 = False
    opts.UseInertialRelief2 = False
    opts.ResultFolder = job & label
    Log "STUDY CREATED " & label & " config=" & cfg
    phase = "bonded interaction"
    mateKind = IIf(id = 5, 0, 1)
    study.ContactManager.SetGlobalContact mateKind, 1
    study.ContactManager.GetGlobalContact t, opt
    Check t = mateKind, "not bonded"
    Log "CONTACT type=" & t & " option=" & opt
    phase = "material assign and readback"
    SetMaterials
    Set loads = study.LoadsAndRestraintsManager
    phase = "support zones"
    n = 0
    For Each k In cs
        Set c = k
        If InStr(c.Name2, "FEA_Annular_Footprint") = 1 And c.GetSuppression <> 0 Then
            Set support(n) = FaceAt(c, 2, -0.002)
            n = n + 1
        End If
    Next
    Check n = 12, "support face count=" & n
    feet = support
    Dim fixed As Object
    Set fixed = loads.AddRestraint(0, (feet), noReference, e)
    Check Not fixed Is Nothing And e = 0, "fixed geometry error=" & e
    Log "FIXED support_faces=" & n
    phase = "permanent remote masses"
    Set c = Instance("V8_27_", 0)
    Set face = FaceAt(c, 2, 1.34)
    Set zRef = face
    Mass face, 5#, 0#, -0.02, 1.46
    Set face = FaceAt(Instance("V8_32_", -1), 2, 0.065)
    Mass face, 2.8, -0.188, 0.132, 0.14
    Set face = FaceAt(Instance("V8_32_", 1), 2, 0.065)
    Mass face, 2.8, 0.188, 0.132, 0.14
    Set face = PanelFace(Instance("V8_29_", 0))
    Mass face, 2.5, 0#, 0.145, 1.15
    phase = "gravity"
    CheckFour
    If id < 3 Then
        StaticGravity zRef
    Else
        ApplyGravity zRef
    End If
    For s = -1 To 1 Step 2
        Set face = FaceAt(Instance("V8_12_", s), 1, -0.182)
            Select Case id
            Case 1
                Mass face, 15.25, s * 0.582, 0#, 0.98
                Mass face, 8.13, s * 0.982, 0#, 0.98
            Case 2
                Mass face, 12.2, s * 0.32, -0.32, 0.98
                Mass face, 6.5, s * 0.32, -0.72, 0.98
            Case Else
                Mass face, 18.7, s * 0.48, -0.18, 1.02
            End Select
    Next
    RunAndRead label
    Exit Sub
Failed:
    Dim failure As String
    failure = "ERROR case=" & id & " stage=" & phase & " " & Err.Description
    Log failure
    Err.Raise 4201, , failure
End Sub

Private Sub SetMaterials()
    Dim b As Object, comp As Object, mat As Object, solids As Object, k As Long, j As Long, e As Long
    Dim compName As String, matName As String, modulus As Double, nu As Double, rho As Double, yield As Double
    Dim value As Double, td As Boolean
    Set solids = study.SolidManager
    Check solids.ComponentCount > 0, "empty Simulation model"
    For k = 0 To solids.ComponentCount - 1
        Set comp = solids.GetComponentAt(k, e)
        Check e = 0 And Not comp Is Nothing, "simulation component " & k & " code=" & e
        compName = comp.ComponentName
        matName = "FEA structural steel 355 MPa": modulus = 210000000000#: nu = 0.3: rho = 7850#: yield = 355000000#
        If InStr(compName, "V8_06_") Or InStr(compName, "V8_12_") Or InStr(compName, "V8_29_") Then
            matName = "FEA 7075-T6 nominal": modulus = 71700000000#: nu = 0.33: rho = 2810#: yield = 503000000#
        ElseIf InStr(compName, "V8_28_") Then
            matName = "FEA 6061-T6 provisional": modulus = 69000000000#: nu = 0.33: rho = 2700#: yield = 240000000#
        ElseIf InStr(compName, "FEA_") Then
            matName = "FEA idealized stiff connection": modulus = 2100000000000#: nu = 0.3: rho = 1#: yield = 355000000#
        End If
        For j = 0 To comp.SolidBodyCount - 1
            Set b = comp.GetSolidBodyAt(j, e)
            Check e = 0 And Not b Is Nothing, "body " & compName & " code=" & e
            Set mat = b.GetDefaultMaterial
            Check Not mat Is Nothing, "default material " & compName
            mat.MaterialName = matName
            mat.MaterialUnits = 0
            mat.ModelType = 0
            mat.SetPropertyByName2 "EX", modulus, False
            mat.SetPropertyByName2 "NUXY", nu, False
            mat.SetPropertyByName2 "DENS", rho, False
            mat.SetPropertyByName2 "SIGYLD", yield, False
            e = b.SetSolidBodyMaterial(mat)
            Check e = 0, "apply material " & compName & " code=" & e
            Set mat = b.GetSolidBodyMaterial
            value = mat.GetPropertyByName2(0, "EX", td)
            Check Abs(value / modulus - 1#) < 0.0001, "elastic modulus readback " & compName
            value = mat.GetPropertyByName2(0, "NUXY", td)
            Check Abs(value - nu) < 0.0001, "Poisson ratio readback " & compName
            value = mat.GetPropertyByName2(0, "DENS", td)
            Check Abs(value / rho - 1#) < 0.0001, "density readback " & compName
            value = mat.GetPropertyByName2(0, "SIGYLD", td)
            Check Abs(value / yield - 1#) < 0.0001, "yield readback " & compName
        Next
        Log "MATERIAL " & compName & " " & matName & " bodies=" & comp.SolidBodyCount
    Next
End Sub

Private Function Instance(ByVal prefix As String, ByVal side As Long) As SldWorks.Component2
    Dim k As Variant, c As SldWorks.Component2, bs As Variant
    For Each k In assy.GetComponents(True)
        Set c = k
        If InStr(c.Name2, prefix) = 1 And c.GetSuppression <> 0 Then
            If side = 0 Then
                Set Instance = c
                Exit Function
            End If
            bs = c.GetBox(False, False)
            If IsArray(bs) Then
                If Sgn(bs(0) + bs(3)) = side Then
                    Set Instance = c
                    Exit Function
                End If
            End If
        End If
    Next
    Check False, "cannot find component " & prefix & " side=" & side
End Function

Private Function FaceAt(ByVal c As SldWorks.Component2, ByVal axis As Long, ByVal at As Double) As SldWorks.Face2
    Set FaceAt = MatchFace(c, axis, at, 0, False)
End Function

Private Function StripFace(ByVal c As SldWorks.Component2, ByVal lane As Long) As SldWorks.Face2
    Set StripFace = MatchFace(c, 1, -0.112, SgnCenter(c) * lane, False)
End Function

Private Function SgnCenter(ByVal c As SldWorks.Component2) As Long
    Dim b As Variant
    b = c.GetBox(False, False)
    SgnCenter = Sgn(b(0) + b(3))
End Function

Private Function PanelFace(ByVal c As SldWorks.Component2) As SldWorks.Face2
    Set PanelFace = MatchFace(c, 1, 0#, 0, True)
End Function

Private Function MatchFace(ByVal c As SldWorks.Component2, ByVal axis As Long, ByVal at As Double, ByVal lane As Long, ByVal tilted As Boolean) As SldWorks.Face2
    Dim pd As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2, best As SldWorks.Face2
    Dim surf As SldWorks.Surface, a As Variant, v As Variant, bb As Variant, norm As Variant
    Dim fits As Boolean, area As Double
    Set pd = c.GetModelDoc2
    Check Not pd Is Nothing, "unresolved " & c.Name2
    For Each a In pd.GetBodies2(0, True)
        Set b = a
        For Each v In b.GetFaces
            Set f = v
            Set surf = f.GetSurface
            If surf.IsPlane Then
                bb = f.GetBox
                norm = f.Normal
                fits = Abs(bb(axis) - at) < 0.00005 And Abs(bb(axis + 3) - at) < 0.00005
                If lane <> 0 Then fits = fits And Sgn(bb(1 - axis) + bb(4 - axis)) = lane And bb(2) < 0.98 And bb(5) > 0.98
                If tilted Then fits = Abs(norm(1)) > 0.9 And Abs(norm(2)) > 0.2 And (bb(1) + bb(4)) / 2 > 0.11 And norm(1) > 0#
                If fits And f.GetArea > area Then
                    area = f.GetArea
                    Set best = f
                End If
            End If
        Next
    Next
    Check Not best Is Nothing, "face selection " & c.Name2 & " axis=" & axis & " at=" & at & " lane=" & lane
    Set MatchFace = c.GetCorrespondingEntity(best)
    Check Not MatchFace Is Nothing, "assembly face " & c.Name2
    If InStr(c.Name2, "FEA_Annular_") <> 1 Then Log "FACE " & c.Name2 & " area_m2=" & area
End Function

Private Sub ApplyGravity(ByVal face As SldWorks.Face2)
    Dim f As SldWorks.Feature, ref As SldWorks.RefPlane, tf As SldWorks.MathTransform
    Dim a As Variant, e As Long, g As Object, gx As Double, gy As Double, gz As Double
    Dim b1 As Double, b2 As Double, b3 As Double
    Set f = doc.FirstFeature
    Do While Not f Is Nothing
        If f.GetTypeName2 = "RefPlane" Then
            Set ref = f.GetSpecificFeature2
            Set tf = ref.Transform
            a = tf.ArrayData
            If Abs(a(8)) > 0.9999 Then Exit Do
        End If
        Set f = f.GetNextFeature
    Loop
    Check Not f Is Nothing, "XY gravity reference plane unavailable"
    Set g = loads.AddGravity(f, e)
    Check Not g Is Nothing And e = 0, "gravity code=" & e
    gx = IIf(activeCase = 3, 9.81, 0)
    gy = IIf(activeCase = 4, -9.81, 0)
    b1 = gx * a(0) + gy * a(1)
    b2 = gx * a(3) + gy * a(4)
    g.GravityBeginEdit
    g.Unit = 0
    g.SetGravitationalAcclerationValues b1, b2, 0#
    g.ReverseDirectionAlongPlaneDir1_2 = (b1 < 0)
    g.ReverseDirectionAlongPlaneDir2_2 = (b2 < 0)
    e = g.GravityEndEdit
    Check e = 0, "gravity commit " & e
    g.GetGravitationalAcclerationValues b1, b2, b3
    Log "GRAVITY " & f.Name & " local=" & b1 & "," & b2 & "," & b3 & " reversed=" & g.ReverseDirectionAlongPlaneDir1_2 & "," & g.ReverseDirectionAlongPlaneDir2_2 & "," & g.ReverseDirectionNormalToPlane2
End Sub

Private Sub Mass(ByVal face As SldWorks.Face2, ByVal m As Double, ByVal x As Double, ByVal y As Double, ByVal z As Double)
    Dim targets As Variant, values As Variant
    Dim remote As Object, e As Long, enabled As Boolean, enabledCode As Long
    targets = Array(face)
    values = Array(m, 0#, 0#, 0#, 0#, 0#, 0#)
    Log "REMOTE BEFORE CREATE kg=" & m
    Set remote = loads.AddRemoteLoad(1, (targets), 2, x, y, z, e)
    Log "REMOTE AFTER CREATE code=" & e
    Check Not remote Is Nothing And e = 0, "remote mass creation code=" & e
    remote.RemoteLoadBeginEdit
    remote.MassUnit = 2
    Log "REMOTE BEFORE SET"
    remote.SetMassValues2 True, (values)
    Log "REMOTE AFTER SET"
    e = remote.RemoteLoadEndEdit
    Log "REMOTE AFTER COMMIT code=" & e
    Check e = 0, "remote mass commit code=" & e
    values = remote.GetMassValues2(enabled)
    Log "REMOTE READBACK v2 enabled=" & enabled & " value_type=" & TypeName(values) & " type=" & remote.LoadType
    If Not MassMatches(values, m) Then
        values = remote.GetMassValues(enabledCode)
        Log "REMOTE READBACK legacy enabled=" & enabledCode & " value_type=" & TypeName(values)
    End If
    If Not MassMatches(values, m) Then
        values = Array(m, 0#, 0#, 0#, 0#, 0#, 0#)
        remote.RemoteLoadBeginEdit
        remote.SetMassValues 1, (values)
        e = remote.RemoteLoadEndEdit
        Check e = 0, "legacy remote mass code=" & e
        values = remote.GetMassValues(enabledCode)
        Log "REMOTE READBACK legacy after set enabled=" & enabledCode & " value_type=" & TypeName(values)
    End If
    Check MassMatches(values, m), "remote mass magnitude not confirmed"
    Check remote.LoadType = 1, "remote mass type not confirmed"
    Log "MASS " & m & " at " & x & "," & y & "," & z
End Sub

Private Function MassMatches(ByVal values As Variant, ByVal expected As Double) As Boolean
    If Not IsArray(values) Then Exit Function
    Log "REMOTE READBACK ARRAY lower=" & LBound(values) & " upper=" & UBound(values)
    If UBound(values) < LBound(values) Then Exit Function
    If Not IsNumeric(values(LBound(values))) Then Exit Function
    Log "REMOTE READBACK MASS kg=" & values(LBound(values))
    MassMatches = Abs(values(LBound(values)) - expected) < 0.0001
End Function

Private Sub RunAndRead(ByVal label As String)
    Dim mesh As Object, result As Object, e As Long
    Dim resultPath As String
    resultPath = job & label & "\raw.txt"
    Set mesh = study.Mesh
    phase = "high-order curvature mesh"
    mesh.Quality = 1
    mesh.MesherType = 1
    mesh.Unit = 0
    mesh.MaxElementSize = 12#
    mesh.MinElementSize = 8#
    e = study.CreateMesh(0, 12#, 8#)
    Log "MESH " & label & " code=" & e & " nodes=" & mesh.NodeCount & " elements=" & mesh.ElementCount
    Check e = 0 And mesh.ElementCount > 0, "mesh failed " & e
    phase = "solver"
    Dim attempt As Long, generated As Boolean, k As Long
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
    WriteLine job & label & "\solved.txt", "RunAnalysis=0"
End Sub

Private Function Exists(ByVal path As String) As Boolean
    Exists = Len(Dir$(path)) > 0
End Function

Private Sub Check(ByVal ok As Boolean, ByVal reason As String)
    If ok=False Then Err.Raise 4201, , reason
End Sub

Private Sub Log(ByVal message As String)
    Dim fileName As String
    fileName=job & "execution.log"
    If manufacturing Then fileName="E:\research\robot_body\output\V8_Manufacturing_Release\Audit\FourGusset_Save.log"
    WriteLine fileName, Format$(Now, "yyyy-mm-dd hh:nn:ss") & " " & message
End Sub

Private Sub WriteLine(ByVal path As String, ByVal message As String)
    Dim f As Integer
    f = FreeFile
    Open path For Append As #f
    Print #f, message
    Close #f
End Sub
Private Sub StaticGravity(ByVal face As SldWorks.Face2)
    Dim f As SldWorks.Feature, ref As SldWorks.RefPlane, tf As SldWorks.MathTransform
    Dim a As Variant, e As Long, g As Object, gx As Double, gy As Double, gz As Double
    Dim b1 As Double, b2 As Double, b3 As Double
    Set f = doc.FirstFeature
    Do While Not f Is Nothing
        If f.GetTypeName2 = "RefPlane" Then
            Set ref = f.GetSpecificFeature2
            Set tf = ref.Transform
            a = tf.ArrayData
            If Abs(a(8)) > 0.9999 Then Exit Do
        End If
        Set f = f.GetNextFeature
    Loop
    Check Not f Is Nothing, "XY gravity reference plane unavailable"
    Set g = loads.AddGravity(f, e)
    Check Not g Is Nothing And e = 0, "gravity code=" & e
    gy = 0#
    If activeCase = 2 Then gy = -2.94
    gx = gy * a(1): b2 = gy * a(4): gz = -9.81 * a(8)
    g.GravityBeginEdit
    g.Unit = 0
    g.ReverseDirectionAlongPlaneDir1_2 = (gx < 0#)
    g.SetGravitationalAcclerationValues gx, b2, gz
    g.ReverseDirectionAlongPlaneDir2_2 = (activeCase = 2)
    g.ReverseDirectionNormalToPlane2 = True
    e = g.GravityEndEdit
    Check e = 0, "gravity commit " & e
    g.GetGravitationalAcclerationValues b1, b2, b3
    Log "GRAVITY " & f.Name & " local=" & b1 & "," & b2 & "," & b3 & " reversed=" & g.ReverseDirectionAlongPlaneDir1_2 & "," & g.ReverseDirectionAlongPlaneDir2_2 & "," & g.ReverseDirectionNormalToPlane2
End Sub


