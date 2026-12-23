Attribute VB_Name = "Run_V8_Modal_Fix"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private Const name As String = "FEA_Modal_Highest"

Public Sub Main()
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
