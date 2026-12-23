Attribute VB_Name = "FGRelease"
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

Public Sub ListenRelease()
    If running Then Exit Sub
    manufacturing=True
    Log "READY FGRelease"
    Dim fs As Object, pulse As Object, nextPulse As Date
    Set fs = CreateObject("Scripting.FileSystemObject")
    On Error GoTo Finish
    running = True
    Do While running And Not fs.FileExists(STAGING & "Audit\release_end.flag")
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
    Log "STOP FGRelease"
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
        Check operation="run_macro" And matches(0).SubMatches(5)="McpBridgeDispatcher.swp" And matches(0).SubMatches(6)="FGRelease","Only four-gusset jobs allowed"
        Select Case CStr(matches(0).SubMatches(7))
        Case "FreezeFour"
            manufacturing=True
            FreezeFour
            manufacturing=False
        Case Else
            Err.Raise 4201, , "Unknown procedure"
        End Select
    End If
    If doc Is Nothing And operation="assembly_status" Then
        Publish fso, Header(taskId,operation,"ok") & ",""listener"":""FGRelease"",""document_path"":""""}"
        fso.DeleteFile processing
        Exit Sub
    End If
    Check Not doc Is Nothing, "No active document"
    Set assy=doc
    payload = Header(taskId, operation, "ok") _
        & ",""listener"":""FGRelease""" _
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
        If StrComp(c.GetPathName(), STAGING & "Parts_4G\" & leaf, vbTextCompare) <> 0 Then Err.Raise 4401, , "Part path mismatch"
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
    Set doc=sw.ActiveDoc
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,dst,vbTextCompare)=0 Then GoTo InspectSaved
        Err.Raise 4201, , "Please start with empty session, no documents will be closed"
    End If
    Check sw.GetDocumentCount=0,"Other files loaded"
    Dim tmp As String
    tmp=STAGING & "FG_Source_Copy.SLDASM"
    CheckDeps src, STAGING
    Log "SOURCE " & src
    If Not Exists(dst) Then
        If Not Exists(tmp) Then fs.CopyFile src,tmp,False
        CheckDeps tmp,STAGING
        RedirectParts tmp,fs
        VerifyLinks tmp,fs
        Set doc = sw.OpenDoc6(tmp,2,3,"V8_Arms_Middle_Panel_Mid",e,w)
        Log "OPEN temp " & e & " w=" & w
        Check e=0 And Not doc Is Nothing, "Open original failed"
        Check StrComp(doc.GetPathName,tmp,vbTextCompare)=0,"Wrong source"
        Check StrComp(sw.ActiveDoc.GetPathName,tmp,vbTextCompare)=0,"Wrong source focus"
        Set assy=doc
        AssertIsolatedAssembly fs, doc
        For Each v In assy.GetComponents(False)
            Set c=v
            Check InStr(1,c.GetPathName(),STAGING & "Parts_4G\",vbTextCompare)=1,"Wrong loaded part"
        Next
        Set assy=doc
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
    VerifyLinks dst,fs
    Set doc=sw.OpenDoc6(dst,2,3,"V8_Arms_Middle_Panel_Mid",e,w)
InspectSaved:
    Check Not doc Is Nothing And e=0,"Reopen failed"
    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"
    Check StrComp(sw.ActiveDoc.GetPathName,dst,vbTextCompare)=0,"Not active after reopen"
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

Private Sub RedirectParts(ByVal path As String, ByVal fs As Object)
    Dim refs As Variant, i As Long, src As String, dst As String, rc As Boolean
    refs=sw.GetDocumentDependencies2(path,False,False,False)
    Check IsArray(refs),"Source references missing"
    For i=LBound(refs)+1 To UBound(refs) Step 2
        src=CStr(refs(i))
        dst=STAGING & "Parts_4G\" & fs.GetFileName(src)
        AssertWorkFile fs,dst,STAGING
        If StrComp(src,dst,vbTextCompare)<>0 Then
            Check StrComp(src,STAGING & "Parts\" & fs.GetFileName(src),vbTextCompare)=0,"Unrecognized source"
            rc=sw.ReplaceReferencedDocument(path,src,dst)
            Log "LINK " & src & " -> " & dst & " rc=" & CInt(rc)
        End If
    Next
End Sub

Private Sub VerifyLinks(ByVal path As String, ByVal fs As Object)
    Dim refs As Variant, i As Long, src As String, names As Object
    Set names=CreateObject("Scripting.Dictionary")
    names.CompareMode=1
    refs=sw.GetDocumentDependencies2(path,False,False,False)
    Check IsArray(refs),"Missing references"
    For i=LBound(refs)+1 To UBound(refs) Step 2
        src=CStr(refs(i))
        AssertWorkFile fs,src,STAGING
        Check StrComp(src,STAGING & "Parts_4G\" & fs.GetFileName(src),vbTextCompare)=0,"Wrong part " & src
        names(src)=True
    Next
    Check names.Count=62,"Expected 62 links"
    Log "LINKS 62 " & path
End Sub
