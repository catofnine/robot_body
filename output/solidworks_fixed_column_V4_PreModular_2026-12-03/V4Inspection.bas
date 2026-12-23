Attribute VB_Name = "V4Inspection"
Option Explicit
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"

Public Sub RunInspection()
    On Error GoTo Failed
    Dim cfg As SldWorks.Configuration, tag As Variant
    Dim imported As SldWorks.ModelDoc2, opt As Boolean, optSaved As Boolean
    Dim stepSettings As Object, errCode As Long, warn As Long, file As String
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V4.txt" For Append As #logId
    Set model = OpenModel(folder & "\Fixed_Column_V4.SLDASM", 2, False)
    Set assembly = model
    VerifyPaths
    For Each tag In Array("Lowest", "Middle", "Highest", "Travel")
        Set cfg = model.GetConfigurationByName("V3_" & CStr(tag))
        If Not cfg Is Nothing Then cfg.Name = "V4_" & CStr(tag)
        Set cfg = model.GetConfigurationByName("V4_" & CStr(tag))
        Must Not cfg Is Nothing, "missing V4 configuration"
        cfg.SuppressNewComponentModels = False
        cfg.SuppressNewFeatures = False
        GoConfig cfg.Name
        CheckFeatures model
        ReportClashes "SOURCE_BASELINE " & cfg.Name
    Next
    GoConfig "V4_Travel"
    SaveNative model
    WriteLog "V4 assembly baseline and configurations saved after recording inherited clashes"
    file = PartPath("24_xArm7_XS1305")
    If Len(Dir$(file)) = 0 Then
        opt = sw.GetUserPreferenceToggle(691)
        optSaved = True
        sw.SetUserPreferenceToggle 691, False
        Set stepSettings = sw.GetImportFileData(folder & "\Input\xArm7_XS1305.step")
        Set imported = sw.LoadFile4(folder & "\Input\xArm7_XS1305.step", "r", stepSettings, errCode)
        Must Not imported Is Nothing, "native arm import failed " & errCode
        WriteLog "ARM_STEP_IMPORTED docType=" & imported.GetType & " code=" & errCode & " name=" & imported.GetTitle
        Must imported.Extension.SaveAs(file, 0, 1, Nothing, errCode, warn), "save arm STEP-derived native part " & errCode & " " & warn
        Must errCode = 0, "arm SaveAs error"
    End If
    If optSaved Then sw.SetUserPreferenceToggle 691, opt
    optSaved = False
    Set imported = OpenModel(file, 1, False)
    CheckFeatures imported
    AuditArm imported
    Close #logId
    Exit Sub
Failed:
    Dim message As String
    message = "V4 INSPECTION ERROR " & Err.Number & ": " & Err.Description
    On Error Resume Next
    If optSaved Then sw.SetUserPreferenceToggle 691, opt
    If logId > 0 Then
        WriteLog message
        Close #logId
    End If
End Sub

Private Sub ReportClashes(ByVal label As String)
    Dim mgr As SldWorks.InterferenceDetectionMgr, hits As Variant, clash As Variant
    Dim members As Variant, m As Variant, c As SldWorks.Component2, h As SldWorks.Interference
    Dim id As String, xform As Variant
    Set mgr = assembly.InterferenceDetectionManager
    mgr.TreatCoincidenceAsInterference = False
    hits = mgr.GetInterferences
    WriteLog label & " interference_count=" & mgr.GetInterferenceCount
    If IsArray(hits) Then
        For Each clash In hits
            Set h = clash
            members = h.Components
            id = ""
            For Each m In members
                Set c = m
                xform = c.Transform2.ArrayData
                id = id & " [" & c.Name2 & " xyz=" & xform(9) * 1000 & "," & xform(10) * 1000 & "," & xform(11) * 1000 & "]"
            Next
            WriteLog label & " CLASH " & Format$(h.Volume * 1000000000#, "0.000") & " mm3 " & id
        Next
    End If
    mgr.Done
End Sub

Private Sub AuditArm(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.PartDoc, parts As Variant, faces As Variant
    Dim item As Variant, obj As Variant, b As SldWorks.Body2, f As SldWorks.Face2, s As SldWorks.Surface
    Dim cylinder As Variant, box As Variant, plane As Variant, j As Long
    Set p = d
    parts = p.GetBodies2(0, False)
    Must IsArray(parts), "STEP native part has no solids"
    WriteLog "ARM_BODY_COUNT=" & (UBound(parts) - LBound(parts) + 1)
    For Each item In parts
        Set b = item
        faces = b.GetFaces
        box = ExactBox(b)
        WriteLog "ARM_BODY " & b.Name & " box_mm=" & BoxValues(box)
        For Each obj In faces
            Set f = obj
            Set s = f.GetSurface
            If s.IsCylinder Then
                cylinder = s.CylinderParams
                If Abs(cylinder(6) - 0.063) < 0.00001 Then
                    WriteLog "ARM_BASE_CYLINDER " & BoxValues(cylinder)
                End If
            End If
        Next
    Next
End Sub

Private Function BoxValues(ByVal v As Variant) As String
    Dim i As Long
    For i = LBound(v) To UBound(v)
        BoxValues = BoxValues & " " & Format$(v(i) * 1000, "0.000")
    Next
End Function

Private Function OpenModel(ByVal path As String, ByVal kind As Long, ByVal readOnly As Boolean) As SldWorks.ModelDoc2
    Dim d As SldWorks.ModelDoc2, current As SldWorks.ModelDoc2, errors As Long, warnings As Long, options As Long
    Set d = sw.GetOpenDocumentByName(path)
    options = 1
    If readOnly Then options = 3
    If d Is Nothing Then Set d = sw.OpenDoc6(path, kind, options, "", errors, warnings)
    Must Not d Is Nothing, "open " & path & " code=" & errors
    Must errors = 0, "open errors " & errors
    Must StrComp(d.GetPathName, path, vbTextCompare) = 0, "wrong opened document: " & d.GetPathName
    Set current = sw.ActivateDoc3(d.GetTitle, False, 2, errors)
    Must Not current Is Nothing, "activate " & d.GetTitle & " code=" & errors
    Set OpenModel = d
End Function

Private Function PartPath(ByVal stem As String) As String
    PartPath = folder & "\Parts\V4_" & stem & ".SLDPRT"
End Function

Private Sub GoConfig(ByVal name As String)
    Dim cfg As SldWorks.Configuration, changed As Boolean
    Set cfg = model.ConfigurationManager.ActiveConfiguration
    If cfg.Name <> name Then changed = model.ShowConfiguration2(name)
    Set cfg = model.ConfigurationManager.ActiveConfiguration
    Must cfg.Name = name, "activate config " & name
    assembly.EditAssembly
    assembly.ResolveAllLightWeightComponents False
End Sub

Private Sub VerifyPaths()
    Dim items As Variant, raw As Variant, c As SldWorks.Component2, prefix As String
    prefix = LCase$(folder & "\Parts\")
    items = assembly.GetComponents(True)
    For Each raw In items
        Set c = raw
        Must Left$(LCase$(c.GetPathName), Len(prefix)) = prefix, "external part reference: " & c.GetPathName
    Next
    WriteLog "All assembly references point to V4 Parts"
End Sub

Private Sub CheckFeatures(ByVal d As SldWorks.ModelDoc2)
    Dim f As SldWorks.Feature
    Dim forced As Boolean, edited As Boolean, needed As Boolean
    forced = d.ForceRebuild3(False)
    edited = d.EditRebuild3
    needed = d.Extension.NeedsRebuild
    WriteLog "rebuild force=" & forced & " edit=" & edited & " needs=" & needed
    Set f = d.FirstFeature
    Do While Not f Is Nothing
        CheckFeature f
        Set f = f.GetNextFeature
    Loop
    Must Not needed, "document still needs rebuild"
End Sub

Private Sub CheckFeature(ByVal f As SldWorks.Feature)
    Dim subf As SldWorks.Feature, warn As Boolean, code As Long
    code = f.GetErrorCode2(warn)
    If code <> 0 Then
        WriteLog "feature=" & f.Name & " code=" & code & " warning=" & warn
        Must warn, "feature error " & f.Name & " code=" & code
    End If
    Set subf = f.GetFirstSubFeature
    Do While Not subf Is Nothing
        CheckFeature subf
        Set subf = subf.GetNextSubFeature
    Loop
End Sub

Private Sub Must(ByVal condition As Boolean, ByVal detail As String)
    If CStr(condition) <> "True" Then Err.Raise 4101, "ColumnV4", detail
End Sub

Private Sub WriteLog(ByVal message As String)
    Print #logId, message
    Close #logId
    Open folder & "\verification_V4.txt" For Append As #logId
End Sub

Private Sub SaveNative(ByVal d As SldWorks.ModelDoc2)
    Dim e As Long, w As Long, ok As Boolean
    Must Left$(LCase$(d.GetPathName), Len(folder) + 1) = LCase$(folder & "\"), "refuse writing outside V4"
    ok = d.Save3(1, e, w)
    WriteLog "save native " & d.GetPathName & " status=" & ok & " error=" & e & " warning=" & w
    Must ok And e = 0, "native save error"
End Sub

Private Function ExactBox(ByVal b As SldWorks.Body2) As Variant
    Dim a(5) As Double, x As Double, y As Double, z As Double
    Must b.GetExtremePoint(-1, 0, 0, x, y, z), "min x"
    a(0) = x
    Must b.GetExtremePoint(0, -1, 0, x, y, z), "min y"
    a(1) = y
    Must b.GetExtremePoint(0, 0, -1, x, y, z), "min z"
    a(2) = z
    Must b.GetExtremePoint(1, 0, 0, x, y, z), "max x"
    a(3) = x
    Must b.GetExtremePoint(0, 1, 0, x, y, z), "max y"
    a(4) = y
    Must b.GetExtremePoint(0, 0, 1, x, y, z), "max z"
    a(5) = z
    ExactBox = a
End Function

