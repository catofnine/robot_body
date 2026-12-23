Attribute VB_Name = "ColumnV4"
Option Explicit

Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"

Public Sub main()
    On Error GoTo Failed
    Dim asmPath As String, config As SldWorks.Configuration
    Dim openDoc As SldWorks.ModelDoc2
    Dim names As Variant, offsets As Variant, tag As Variant, index As Long
    Dim carrier As SldWorks.Component2, f As SldWorks.Feature
    Dim limits As SldWorks.DistanceMateFeatureData

    Set sw = Application.SldWorks
    stage = "check target and source snapshot"
    asmPath = folder & "\Fixed_Column_V4.SLDASM"
    logId = FreeFile
    Open folder & "\verification_V4.txt" For Append As #logId
    WriteLog "V3 derivation revision=" & sw.RevisionNumber()
    Must Left$(sw.RevisionNumber(), 3) = "32.", "SolidWorks 2024 required"
    Must Len(Dir$(folder & "\V3_Source_Baseline.csv")) > 0, "missing staged historical baseline"
    Set openDoc = sw.GetOpenDocumentByName(asmPath)
    If Not openDoc Is Nothing Then CheckStoredDependencies asmPath
    stage = "rewrite closed V3 document references"
    If openDoc Is Nothing Then RewriteV4References asmPath
    CheckStoredDependencies asmPath
    stage = "open isolated V3 assembly"
    Set model = OpenModel(asmPath, 2, False)
    Set assembly = model
    VerifyPaths
    names = Array("Lowest", "Middle", "Highest", "Travel")
    offsets = Array(0#, 0.3, 0.6, 0.3)
    For Each tag In names
        Set config = model.GetConfigurationByName("V3_" & CStr(tag))
        If Not config Is Nothing Then config.Name = "V4_" & CStr(tag)
        Set config = model.GetConfigurationByName("V4_" & CStr(tag))
        Must Not config Is Nothing, "missing renamed configuration " & CStr(tag)
    Next
    stage = "check inherited geometry and mates"
    For index = 0 To UBound(names)
        tag = "V4_" & CStr(names(index))
        GoConfig CStr(tag)
        VerifyPaths
        VerifyCount 29, CStr(tag)
        Set carrier = FindComponent("06_Carrier", 1)
        CheckAssembly carrier, CDbl(offsets(index)), "DERIVED_V3_GEOMETRY " & CStr(tag)
    Next
    Set f = assembly.FeatureByName("Travel_Limit_0_to_600_mm")
    Must Not f Is Nothing, "travel mate missing"
    Must f.GetTypeName2 = "MateLimitDistanceDim", "travel mate wrong type"
    Set limits = f.GetDefinition
    Must Abs(limits.MinimumDistance) < 0.0000001, "travel lower limit"
    Must Abs(limits.MaximumDistance - 0.6) < 0.0000001, "travel upper limit"
    WriteLog "Inherited mate limits verified: 0 and 600 mm"
    stage = "save derived assembly only"
    GoConfig "V4_Travel"
    SaveNative model
    sw.CloseDoc model.GetTitle
    Set model = Nothing
    Set assembly = Nothing
    CheckStoredDependencies asmPath
    WriteLog "ISOLATED DERIVATION COMPLETE. GEOMETRY IS INHERITED V3."
    Close #logId
    Exit Sub
Failed:
    Dim failure As String
    failure = "V3 ERROR stage=" & stage & " number=" & Err.Number & " description=" & Err.Description
    If logId > 0 Then
        WriteLog failure
        Close #logId
    End If
End Sub

Private Sub RewriteV4References(ByVal target As String)
    Dim links As Variant, i As Long, oldPath As String, fileName As String
    Dim newPath As String, lead As String
    lead = LCase$(folder & "\Parts\")
    links = sw.GetDocumentDependencies2(target, False, False, False)
    Must IsArray(links), "no stored assembly dependencies"
    Must UBound(links) - LBound(links) + 1 = 46, "expected 23 stored dependencies"
    For i = LBound(links) + 1 To UBound(links) Step 2
        oldPath = CStr(links(i))
        If Left$(LCase$(oldPath), Len(lead)) <> lead Then
            fileName = Mid$(oldPath, InStrRev(oldPath, "\") + 1)
            Must Left$(fileName, 3) = "V3_", "unexpected source dependency " & oldPath
            Must LCase$(Right$(fileName, 7)) = ".sldprt", "unexpected dependency type " & oldPath
            newPath = folder & "\Parts\V4_" & Mid$(fileName, 4)
            Must Len(Dir$(newPath)) > 0, "missing staged part " & newPath
            Must sw.ReplaceReferencedDocument(target, oldPath, newPath), "failed reference replacement " & oldPath
            WriteLog "Replaced reference " & newPath
        End If
    Next
End Sub

Private Sub CheckStoredDependencies(ByVal target As String)
    Dim links As Variant, i As Long, p As String, lead As String, seen As Object
    lead = LCase$(folder & "\Parts\")
    links = sw.GetDocumentDependencies2(target, True, False, False)
    Must IsArray(links), "no stored dependencies after rewrite"
    Set seen = CreateObject("Scripting.Dictionary")
    seen.CompareMode = vbTextCompare
    For i = LBound(links) + 1 To UBound(links) Step 2
        p = CStr(links(i))
        Must Left$(LCase$(p), Len(lead)) = lead, "external stored dependency: " & p
        Must Len(Dir$(p)) > 0, "unresolved dependency: " & p
        If Not seen.Exists(p) Then seen.Add p, True
    Next
    Must seen.Count = 23, "wrong unique stored dependency count: " & seen.Count
    WriteLog "Stored dependency check: 23 unique V4 parts"
End Sub

Private Function PartPath(ByVal stem As String) As String
    PartPath = folder & "\Parts\V4_" & stem & ".SLDPRT"
End Function

Private Function LocateComponent(ByVal stem As String, ByVal instance As Long) As SldWorks.Component2
    Dim items As Variant, q As Variant, c As SldWorks.Component2, n As String
    items = assembly.GetComponents(True)
    For Each q In items
        Set c = q
        If StrComp(c.GetPathName, PartPath(stem), vbTextCompare) = 0 Then
            n = c.Name2
            If Right$(n, Len(CStr(instance)) + 1) = "-" & instance Then
                Set LocateComponent = c
                Exit Function
            End If
        End If
    Next
End Function

Private Function FindComponent(ByVal stem As String, ByVal instance As Long) As SldWorks.Component2
    Set FindComponent = LocateComponent(stem, instance)
    Must Not FindComponent Is Nothing, "component " & stem & " instance=" & instance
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

Private Sub VerifyCount(ByVal expected As Long, ByVal label As String)
    Dim raw As Variant, c As SldWorks.Component2, items As Variant, n As Long
    items = assembly.GetComponents(True)
    For Each raw In items
        Set c = raw
        If c.GetSuppression2 = 2 Or c.GetSuppression2 = 3 Then n = n + 1
    Next
    WriteLog label & " resolved_components=" & n
    Must n = expected, "expected resolved component count " & expected
End Sub

Private Sub SaveNative(ByVal d As SldWorks.ModelDoc2)
    Dim e As Long, w As Long, ok As Boolean
    Must Left$(LCase$(d.GetPathName), Len(folder) + 1) = LCase$(folder & "\"), "refuse writing outside V4"
    ok = d.Save3(1, e, w)
    WriteLog "save native " & d.GetPathName & " status=" & ok & " error=" & e & " warning=" & w
    Must ok And e = 0, "native save error"
End Sub

Private Sub Must(ByVal condition As Boolean, ByVal detail As String)
    If CStr(condition) <> "True" Then Err.Raise 4101, "ColumnV4", detail
End Sub

Private Sub WriteLog(ByVal message As String)
    Print #logId, message
    Close #logId
    Open folder & "\verification_V4.txt" For Append As #logId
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

Private Sub CheckAssembly(ByVal c As SldWorks.Component2, ByVal expected As Double, ByVal label As String, Optional ByVal rebuild As Boolean = True)
    Dim p As Variant, hits As Variant, mgr As Object, n As Long, k As Long
    If rebuild Then CheckFeatures model
    Dim xform As SldWorks.MathTransform
    Set xform = c.Transform2
    p = xform.ArrayData
    WriteLog label & " carrier_xyz_mm=" & Format$(p(9) * 1000, "0.000") & "," & Format$(p(10) * 1000, "0.000") & "," & Format$(p(11) * 1000, "0.000")
    Must Abs(p(9)) + Abs(p(10) + 0.2) + Abs(p(11) - expected) < 0.00001, "unexpected carrier location"
    Must Abs(p(0) - 1) + Abs(p(4) - 1) + Abs(p(8) - 1) < 0.00001, "unexpected carrier rotation"
    Set mgr = assembly.InterferenceDetectionManager
    mgr.TreatCoincidenceAsInterference = False
    hits = mgr.GetInterferences
    n = mgr.GetInterferenceCount
    WriteLog label & " interference_count=" & n
    If IsArray(hits) Then
        For k = LBound(hits) To UBound(hits)
            WriteLog "interference_mm3=" & hits(k).Volume * 1000000000#
        Next
    End If
    mgr.Done
    Must n = 0, "assembly has interferences"
End Sub




