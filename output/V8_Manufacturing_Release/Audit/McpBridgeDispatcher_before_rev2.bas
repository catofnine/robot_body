Attribute VB_Name = "McpBridgeDispatcher"
Option Explicit

Private Const BRIDGE As String = "E:\research\robot_body\mcp_server\mcp_bridge\"
Private Const FEA As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private Const name As String = "FEA_Modal_Highest"
Private Const STEP_AP_PREFERENCE As Long = 75
Private Const ASSEMBLY_DOCUMENT As Long = 2
Private Const SAVE_SILENTLY As Long = 1

Public Sub Main()
    On Error GoTo Failed
    Dim sw As Object, doc As Object, fso As Object, pattern As Object, matches As Object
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
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    If doc Is Nothing Then Err.Raise 4401, , "No active SolidWorks document"
    If doc.GetType <> ASSEMBLY_DOCUMENT Then Err.Raise 4401, , "The active document must be an assembly"

    Select Case operation
        Case "switch_configuration", "run_macro", "run_v8_modal"
            If StrComp(doc.GetPathName(), FEA & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) <> 0 Then Err.Raise 4401, , "FEA copy required"
            AssertIsolatedAssembly fso, doc
            Dim arg As String, runError As Long
            If operation = "run_v8_modal" Then
                RunV8Modal
            ElseIf operation = "switch_configuration" Then
                arg = matches(0).SubMatches(3)
                If Not doc.ShowConfiguration2(arg) Then Err.Raise 4401, , "Configuration switch failed"
            Else
                arg = FEA & matches(0).SubMatches(5)
                AssertWorkFile fso, arg
                If Not sw.RunMacro2(arg, CStr(matches(0).SubMatches(6)), CStr(matches(0).SubMatches(7)), 1, runError) Then Err.Raise 4401, , "RunMacro2 failed: " & runError
            End If
        Case "rebuild"
            AssertIsolatedAssembly fso, doc
            If Not doc.ForceRebuild3(False) Then Err.Raise 4401, , "Assembly rebuild reported errors"
        Case "export_step"
            AssertIsolatedAssembly fso, doc
            exportPath = BRIDGE & "outbox\" & taskId & ".step"
            AssertLocalTree fso, exportPath
            If fso.FileExists(exportPath) Then Err.Raise 4401, , "STEP destination already exists"
            ExportStep sw, doc, exportPath, warnings
    End Select
    payload = Header(taskId, operation, "ok") _
        & ",""solidworks_revision"":" & JsonString(sw.RevisionNumber()) _
        & ",""document_path"":" & JsonString(doc.GetPathName()) _
        & ",""configuration"":" & JsonString(doc.ConfigurationManager.ActiveConfiguration.Name) _
        & ",""configurations"":" & ConfigurationList(doc) _
        & ",""component_count"":" & CStr(doc.GetComponentCount(False)) _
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
    AssertWorkFile fso, doc.GetPathName()
    deps = doc.Extension.GetDependencies(True, False, False, False, False)
    If Not IsArray(deps) Then deps = doc.GetDependencies2(True, False, False)
    If Not IsArray(deps) Then deps = Application.SldWorks.GetDocumentDependencies2(doc.GetPathName(), True, False, False)
    If IsArray(deps) Then
        If (UBound(deps) - LBound(deps) + 1) Mod 2 <> 0 Then Err.Raise 4401, , "Unexpected dependency list"
        For i = LBound(deps) + 1 To UBound(deps) Step 2
            AssertWorkFile fso, CStr(deps(i))
        Next
    ElseIf doc.GetComponentCount(False) > 0 Then
        Err.Raise 4401, , "All three dependency queries failed for " & doc.GetPathName()
    End If
    items = doc.GetComponents(False)
    If Not IsArray(items) Then Err.Raise 4401, , "Cannot enumerate assembly instances"
    If UBound(items) - LBound(items) + 1 <> doc.GetComponentCount(False) Then Err.Raise 4401, , "Incomplete instance list"
    If IsArray(items) Then
        For Each item In items
            Set component = item
            AssertWorkFile fso, component.GetPathName()
            Dim loaded As Object
            Set loaded = component.GetModelDoc2()
            If Not loaded Is Nothing Then AssertWorkFile fso, loaded.GetPathName()
        Next
    End If
End Sub

Private Sub AssertWorkFile(ByVal fso As Object, ByVal filePath As String)
    Dim fullPath As String, workRoot As String
    workRoot = FEA
    fullPath = fso.GetAbsolutePathName(filePath)
    If StrComp(Left$(fullPath, Len(workRoot)), workRoot, vbTextCompare) <> 0 _
        Or Not fso.FileExists(fullPath) Then Err.Raise 4401, , "Assembly and references must exist under isolated FEA directory"
    AssertLocalTree fso, fullPath
End Sub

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
    If Not sw.SetUserPreferenceIntegerValue(STEP_AP_PREFERENCE, 214) Then Err.Raise 4401, , "Cannot select AP214"
    doc.ClearSelection2 True
    saved = doc.Extension.SaveAs(path, 0, SAVE_SILENTLY, Nothing, errors, warnings)
    restored = sw.SetUserPreferenceIntegerValue(STEP_AP_PREFERENCE, original)
    If Not restored Then Err.Raise 4401, , "Cannot restore the STEP export preference"
    If Not saved Or errors <> 0 Then Err.Raise 4401, , "STEP export failed, code " & errors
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

Private Sub RunV8Modal()
    On Error GoTo Failed
    Dim sw As Object, doc As Object, app As Object, sdk As Object, sd As Object, mgr As Object
    Dim s As Object, opts As Object, lbc As Object, li As Object, mesh As Object, r As Object
    Dim cg As Long, co As Long, i As Long, e As Long, f As Long, m As Long, active As Long
    Dim v As Variant, c As Object, stage As String, warning As Long
    stage = "source path"
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    If StrComp(doc.GetPathName, root & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) <> 0 Then Err.Raise 4381, , "isolated assembly required"
    stage = "add-in"
    Set app = sw.GetAddInObject("SldWorks.Simulation")
    If app Is Nothing Then
        e = sw.LoadAddIn("E:\sw\SOLIDWORKS\Simulation\cosworks.dll")
        Log "Add-in load " & e
        Set app = sw.GetAddInObject("SldWorks.Simulation")
    End If
    Set sdk = app.CosmosWorks
    Set sd = sdk.ActiveDoc
    Set mgr = sd.StudyManager
    stage = "study"
    For i = 0 To mgr.StudyCount - 1
        Set s = mgr.GetStudy(i)
        If s.Name = name Then Exit For
    Next
    If i = mgr.StudyCount Then Err.Raise 4381, , "frequency study missing"
    mgr.ActiveStudy = i
    If doc.ConfigurationManager.ActiveConfiguration.Name <> "V8_FEA_Idealized" Then doc.ShowConfiguration2 "V8_FEA_Idealized"
    If s.ConfigurationName <> "V8_FEA_Idealized" Then Err.Raise 4381, , "unexpected study configuration"
    For Each v In doc.GetComponents(True)
        Set c = v
        If InStr(1, c.GetPathName, root & "Parts\", vbTextCompare) <> 1 Then Err.Raise 4381, , "outside reference: " & c.GetPathName
        If c.GetSuppression <> 0 Then active = active + 1
    Next
    Log "Configuration=" & s.ConfigurationName & " active components=" & active
    stage = "contact and fixtures"
    s.ContactManager.GetGlobalContact cg, co
    Log "Global contact=" & cg & ", option=" & co & " (frequency bonded=0)"
    If cg <> 0 Then
        s.ContactManager.SetGlobalContact 0, 1
        s.ContactManager.GetGlobalContact cg, co
        If cg <> 0 Then Err.Raise 4381, , "bonded contact write failed"
        Log "Global contact restored to bonded"
    End If
    Set opts = s.FrequencyStudyOptions
    Log "Modes=" & opts.NoOfFrequencies & " soft springs=" & opts.UseSoftSpring2 & " solver=" & opts.SolverType
    Set lbc = s.LoadsAndRestraintsManager
    For i = 0 To lbc.Count - 1
        Set li = lbc.GetLoadsAndRestraints(i, e)
        Log "Load/fixture " & i & " type=" & li.Type & " entities=" & li.EntityCount & " state=" & li.State
        If li.Type = 2 Then f = f + li.EntityCount
        If li.Type = 11 Or li.Type = 31 Then m = m + 1
    Next
    Log "Fixture faces=" & f & " remote items=" & m
    If f <> 12 Or m <> 6 Or opts.NoOfFrequencies <> 6 Then Err.Raise 4381, , "study prerequisites differ from approved setup"
    stage = "independent curvature mesh"
    opts.ResultFolder = root & "Results\" & name
    Set mesh = s.Mesh
    mesh.Quality = 1
    mesh.MesherType = 1
    mesh.Unit = 0
    mesh.MaxElementSize = 12#
    mesh.MinElementSize = 8#
    stage = "local mesh control"
    Dim faces() As Variant, part As Object, solid As Variant, face As Variant
    Dim faceCount As Long, supports As Long, gussets As Long, control As Object
    Dim targetFaces As Variant, beforeCount As Long
    For Each v In doc.GetComponents(True)
        Set c = v
        If c.GetSuppression <> 0 Then
            If InStr(c.Name2, "FEA_Annular_Footprint") = 1 Or InStr(c.Name2, "V8_15_Outer_Gusset") = 1 Then
                If InStr(c.Name2, "FEA_Annular_Footprint") = 1 Then
                    supports = supports + 1
                Else
                    gussets = gussets + 1
                End If
                Set part = c.GetModelDoc2()
                beforeCount = faceCount
                For Each solid In part.GetBodies2(0, True)
                    For Each face In solid.GetFaces()
                        ReDim Preserve faces(0 To faceCount)
                        Set faces(faceCount) = c.GetCorrespondingEntity(face)
                        If faces(faceCount) Is Nothing Then Err.Raise 4381, , "Unmapped face " & c.Name2
                        faceCount = faceCount + 1
                    Next
                Next
                If faceCount = beforeCount Then Err.Raise 4381, , "No faces for " & c.Name2
            End If
        End If
    Next
    If supports <> 12 Or gussets <> 6 Then Err.Raise 4381, , "Unexpected support or gusset count"
    targetFaces = faces
    e = 0
    Set control = mesh.ApplyMeshControl((targetFaces), e)
    Log "ApplyMeshControl faces=" & faceCount & " code=" & e
    If control Is Nothing Or e <> 0 Then Err.Raise 4381, , "ApplyMeshControl code=" & e
    control.MeshControlBeginEdit
    control.Units = 0
    control.ElementSize = 4#
    control.Ratio = 1.5
    e = control.MeshControlEndEdit()
    Log "MeshControlEndEdit code=" & e & " entities=" & control.EntityCount & " size=" & control.ElementSize
    If e <> 0 Or control.EntityCount <> faceCount Or Abs(control.ElementSize - 4#) > 0.00001 Then Err.Raise 4381, , "4 mm control verification failed"
    stage = "independent curvature mesh"
    e = s.CreateMesh(0, 12#, 8#)
    Log "Independent mesh code=" & e & " nodes=" & mesh.NodeCount & " elements=" & mesh.ElementCount
    If e <> 0 Or mesh.ElementCount = 0 Then Err.Raise 4381, , "mesh failed"
    stage = "frequency solve"
    Log "Calling RunAnalysis"
    e = s.RunAnalysis()
    Log "SOLVER " & name & " code=" & e
    If e <> 0 Then Err.Raise 4381, , "RunAnalysis code=" & e
    Set r = s.Results
    FileArray "frequency_raw", r.GetResonantFrequencies(e), e
    FileArray "participation_raw", r.GetMassParticipation(e), e
    Dim hf As Integer
    hf = FreeFile
    Open root & "Results\" & name & "\completed_corrected.txt" For Output As #hf
    Print #hf, "SolidWorks Simulation frequency solve returned 0"
    Close #hf
    Exit Sub
Failed:
    Dim why As String
    why = stage & ": " & Err.Description
    Log why
    Err.Raise 4381, , why
End Sub

Private Sub FileArray(ByVal key As String, ByVal values As Variant, ByVal code As Long)
    Dim f As Integer, line As String, v As Variant
    line = key & ",api_error=" & code
    If IsArray(values) Then
        For Each v In values
            line = line & "," & CStr(v)
        Next
    End If
    f = FreeFile
    Open root & "Results\" & name & "\raw.txt" For Append As #f
    Print #f, line
    Close #f
End Sub

Private Sub Log(ByVal message As String)
    Dim f As Integer
    f = FreeFile
    Open root & "Audit\Modal_Retry.txt" For Append As #f
    Print #f, Format$(Now, "yyyy-mm-dd hh:nn:ss") & " " & message
    Close #f
End Sub
