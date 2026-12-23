Attribute VB_Name = "V3DriveSafety"
Option Explicit

Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V3"
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String

Public Sub BuildDriveSafety()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, target As String, existing As Collection, name As Variant, item As Variant
    Dim carrier As SldWorks.Component2, upper As SldWorks.Component2, col As SldWorks.Component2
    Dim old As SldWorks.Component2, base As SldWorks.Component2, mate As SldWorks.Feature
    Dim i As Long, cfgs As Variant, heights As Variant, partPaths As Variant, opt As Boolean, optSet As Boolean

    Set sw = Application.SldWorks
    Set existing = New Collection
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId
    target = folder & "\Fixed_Column_V3.SLDASM"
    stage = "open V3 interfaces"
    CheckStoredDependencies target
    Set model = OpenModel(target, 2, False)
    Set assembly = model
    GoConfig "V3_Travel"
    VerifyPaths
    Must Not LocateComponent("17_Nut_Bracket", 1) Is Nothing, "complete interface stage first"
    opt = sw.GetUserPreferenceToggle(10)
    optSet = True
    sw.SetUserPreferenceToggle 10, False

    stage = "stepped drive shaft"
    Set d = OpenModel(PartPath("05_Screw"), 1, False)
    BuildScrew d
    existing.Add d

    stage = "lower floating bearing envelope with buffer seats"
    Set d = OpenModel(PartPath("14_Bearing_Envelope"), 1, False)
    BuildLower d
    existing.Add d

    stage = "make motor mount, servo, two safety items, headplate and coupling"
    partPaths = Array("18_Motor_Mount", "19_Servo_Motor", "20_Fall_Arrestor", "21_Poly_Buffer", "22_Upper_Thrust_Support", "23_Coupling_Envelope")
    For i = 0 To UBound(partPaths)
        name = partPaths(i)
        stage = "build " & CStr(name)
        Set d = NewPart(CStr(name))
        BuildNew d, i
        SaveNew d, CStr(name)
    Next

    stage = "install and mate upper drive and safety layout"
    Set model = OpenModel(target, 2, False)
    Set assembly = model
    GoConfig "V3_Travel"
    Set carrier = FindComponent("06_Carrier", 1)
    Set col = FindComponent("02_Column", 1)
    Set base = FindComponent("01_Base", 1)
    Set old = LocateComponent("14_Bearing_Envelope", 2)
    If Not old Is Nothing Then
        RemoveFeature model, "V21_Fixed_Bearing_Upper", False
        model.ClearSelection2 True
        Must old.Select4(False, Nothing, False), "select obsolete upper envelope"
        Must model.Extension.DeleteSelection2(1), "remove upper bearing instance"
        model.ClearSelection2 True
    End If
    Install "22_Upper_Thrust_Support", 1, 0, -0.161, 1.265, col, "V3_Fixed_TopSupport"
    Set upper = FindComponent("22_Upper_Thrust_Support", 1)
    Install "18_Motor_Mount", 1, 0, -0.161, 1.332, upper, "V3_Fixed_MotorMount"
    Install "19_Servo_Motor", 1, 0, -0.161, 1.405, upper, "V3_Fixed_Servo"
    Install "23_Coupling_Envelope", 1, 0, -0.161, 1.344, upper, "V3_Fixed_Coupler"
    Install "20_Fall_Arrestor", 1, -0.12, -0.158, 0.68, carrier, "V3_Rigid_Brake_Left"
    Install "20_Fall_Arrestor", 2, 0.12, -0.158, 0.68, carrier, "V3_Rigid_Brake_Right"
    Install "21_Poly_Buffer", 1, -0.032, -0.198, 0.046, base, "V3_Fixed_Buffer_BL"
    Install "21_Poly_Buffer", 2, 0.032, -0.198, 0.046, base, "V3_Fixed_Buffer_BR"
    Install "21_Poly_Buffer", 3, -0.032, -0.198, 1.245, upper, "V3_Fixed_Buffer_TL"
    Install "21_Poly_Buffer", 4, 0.032, -0.198, 1.245, upper, "V3_Fixed_Buffer_TR"

    stage = "four configurations and safety clearances"
    cfgs = Array("V3_Lowest", "V3_Middle", "V3_Highest", "V3_Travel")
    heights = Array(0#, 0.3, 0.6, 0.3)
    For i = 0 To 3
        GoConfig CStr(cfgs(i))
        VerifyPaths
        VerifyCount 29, CStr(cfgs(i))
        CheckAssembly FindComponent("06_Carrier", 1), CDbl(heights(i)), "V3_FINAL " & CStr(cfgs(i))
        LogSafetyClearances CStr(cfgs(i))
        If i = 0 Or i = 2 Then CaptureViews i
    Next
    stage = "save final V3"
    For Each item In existing
        Set d = item
        CheckFeatures d
        SaveNative d
    Next
    GoConfig "V3_Travel"
    SaveNative model
    sw.CloseDoc model.GetTitle
    Set model = Nothing
    Set assembly = Nothing
    CheckStoredDependencies target
    stage = "reopen and check all saved parts"
    VerifySavedParts
    Set model = OpenModel(target, 2, False)
    Set assembly = model
    For i = 0 To 3
        GoConfig CStr(cfgs(i))
        VerifyPaths
        CheckAssembly FindComponent("06_Carrier", 1), CDbl(heights(i)), "V3_DISK " & CStr(cfgs(i))
    Next
    GoConfig "V3_Travel"
    CheckMotionDefinition
    WriteLog "V3 DRIVE AND SAFETY LAYOUT COMPLETE (engineering envelopes)"
    GoTo Cleanup
Failed:
    If logId > 0 Then WriteLog "V3 DRIVE ERROR stage=" & stage & " number=" & Err.Number & " description=" & Err.Description
Cleanup:
    On Error Resume Next
    If optSet Then sw.SetUserPreferenceToggle 10, opt
    If logId > 0 Then Close #logId
End Sub

Private Sub BuildScrew(ByVal d As SldWorks.ModelDoc2)
    If Not FindFeature(d, "V3_Drive_Journal_19") Is Nothing Then Exit Sub
    RemoveFeature d, "Envelope", False
    TubeXY d, "V3_Floating_Journal_20", 0, 0, 10, 0, 0, 69, True
    TubeXY d, "V3_R25x10_Thread_Envelope", 0, 0, 12.5, 0, 69, 1160, True
    TubeXY d, "V3_Thrust_Journal_20", 0, 0, 10, 0, 1229, 69, True
    TubeXY d, "V3_Drive_Journal_19", 0, 0, 9.5, 0, 1298, 34, True
End Sub

Private Sub BuildLower(ByVal d As SldWorks.ModelDoc2)
    If Not FindFeature(d, "BF20_Layout_88mm") Is Nothing Then Exit Sub
    RemoveFeature d, "V21_Two_Feet", False
    RemoveFeature d, "Bearing_Plate", False
    StartXY d
    RectangleXY d, -37, -26, -22, 26
    RectangleXY d, 22, -26, 37, 26
    ExtrudeXY d, "BF20_Separate_Feet", 0, 16, False
    StartXY d
    PolygonXY d, Array(-44, 36, 44, 36, 44, -24, 46, -24, 46, -50, 18, -50, 18, -36, -18, -36, -18, -50, -46, -50, -46, -24, -44, -24)
    CircleXY d, 0, 0, 10.1
    ExtrudeXY d, "BF20_Layout_88mm", 16, 10, True
End Sub

Private Sub BuildNew(ByVal d As SldWorks.ModelDoc2, ByVal part As Long)
    If Not FindFeature(d, "V3_Primary") Is Nothing Then Exit Sub
    Dim p As SldWorks.PartDoc, matePitch As Double
    Select Case part
        Case 0
            StartXY d
            RectangleXY d, -47, -36, -37, 36
            RectangleXY d, 37, -36, 47, 36
            ExtrudeXY d, "V3_Primary", 0, 65, False
            StartXY d
            RectangleXY d, -50, -50, 50, 50
            CircleXY d, 0, 0, 35
            MotorBoltPattern d
            ExtrudeXY d, "80_Frame_Motor_Interface", 65, 8, True
        Case 1
            StartXY d
            RectangleXY d, -40, -40, 40, 40
            MotorBoltPattern d
            ExtrudeXY d, "V3_Primary", 0, 8, True
            BoxXY d, "Motor_Brake_Body", -40, -40, 40, 40, 8, 115.3, True
            TubeXY d, "Pilot_70", 0, 0, 35, 0, -3, 3, True
            TubeXY d, "Keyed_Shaft_19_Envelope", 0, 0, 9.5, 0, -35, 32, True
            BoxXY d, "Rear_Cable_Envelope", -17.5, 40, 17.5, 70, 91, 25, True
        Case 2
            StartXY d
            PolygonXY d, Array(-37.5, -40, 37.5, -40, 37.5, -8, 11.7, -8, 11.7, -22.4, -11.7, -22.4, -11.7, -8, -37.5, -8)
            ExtrudeXY d, "V3_Primary", -47, 94, True
        Case 3
            TubeXY d, "V3_Primary", 0, 0, 12.5, 0, 0, 20, True
        Case 4
            StartXY d
            PolygonXY d, Array(-45, -50, 45, -50, 45, -44, 44, -44, 44, 36, -44, 36, -44, -44, -45, -44)
            CircleXY d, 0, 0, 10.1
            ExtrudeXY d, "V3_Primary", 0, 35, True
            BoxXY d, "Thrust_Web_to_Top_Cap", -44, 24, 44, 36, 35, 20, True
            StartXY d
            PolygonXY d, Array(-175, 36, -50, 36, -50, -50, 50, -50, 50, 36, 175, 36, 175, 286, -175, 286)
            CircleXY d, 0, 0, 11
            ExtrudeXY d, "Full_Perimeter_Column_Cap", 55, 12, True
        Case 5
            TubeXY d, "V3_Primary", 0, 0, 20, 9.6, 0, 50, True
    End Select
    CheckFeatures d
End Sub

Private Sub MotorBoltPattern(ByVal d As SldWorks.ModelDoc2)
    Dim a As Variant, b As Variant, off As Double
    off = 45# / Sqr(2#)
    For Each a In Array(-off, off)
        For Each b In Array(-off, off)
            CircleXY d, CDbl(a), CDbl(b), 3.3
        Next
    Next
End Sub

Private Sub BoxXY(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double, ByVal z As Double, ByVal h As Double, ByVal merge As Boolean)
    StartXY d
    RectangleXY d, x0, y0, x1, y1
    ExtrudeXY d, name, z, h, merge
End Sub

Private Sub TubeXY(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal x As Double, ByVal y As Double, ByVal r As Double, ByVal inner As Double, ByVal z As Double, ByVal h As Double, ByVal merge As Boolean)
    StartXY d
    CircleXY d, x, y, r
    If inner > 0 Then CircleXY d, x, y, inner
    ExtrudeXY d, name, z, h, merge
End Sub

Private Sub Install(ByVal stem As String, ByVal occurrence As Long, ByVal x As Double, ByVal y As Double, ByVal z As Double, ByVal anchor As SldWorks.Component2, ByVal mateName As String)
    Dim c As SldWorks.Component2
    If Not assembly.FeatureByName(mateName) Is Nothing Then Exit Sub
    Set c = LocateComponent(stem, occurrence)
    If c Is Nothing Then Set c = AddPart("V3_" & stem, Transform(x, y, z))
    AddMate anchor, c, 16, mateName
    CheckFeatures model
End Sub

Private Function ComponentBounds(ByVal stem As String, ByVal occurrence As Long) As Variant
    Dim c As SldWorks.Component2
    Set c = FindComponent(stem, occurrence)
    ComponentBounds = c.GetBox(False, False)
End Function

Private Sub LogSafetyClearances(ByVal config As String)
    Dim c As Variant, b As Variant, top As Variant, low As Variant, u As Variant, l As Variant, r As Variant
    c = ComponentBounds("06_Carrier", 1)
    b = ComponentBounds("20_Fall_Arrestor", 2)
    top = ComponentBounds("22_Upper_Thrust_Support", 1)
    low = ComponentBounds("14_Bearing_Envelope", 1)
    u = ComponentBounds("21_Poly_Buffer", 3)
    l = ComponentBounds("21_Poly_Buffer", 1)
    r = ComponentBounds("09_Block_Lower_Right", 1)
    WriteLog config & " clearance_mm buffer_lower=" & (c(2) - l(5)) * 1000 & " buffer_upper=" & (u(2) - c(5)) * 1000 & " support_lower=" & (c(2) - low(5)) * 1000 & " support_upper=" & (top(2) - c(5)) * 1000
    WriteLog config & " brake_X_projection_mm=" & (0.158 - b(3)) * 1000 & " brake_to_front_gusset_Z_projection_mm=" & (b(2) - 0.2) * 1000 & " lower_block_to_brake_Z_mm=" & (b(2) - r(5)) * 1000
    Must c(2) > l(5) And u(2) > c(5), "buffer contact in rated travel envelope"
    Must b(2) > 0.2, "brake enters front gusset height"
End Sub

Private Sub CaptureViews(ByVal pose As Long)
    Dim side As Variant, front As Variant
    side = Array(0#, 0#, 1#, 1#, 0#, 0#, 0#, 1#, 0#)
    front = Array(1#, 0#, 0#, 0#, 0#, -1#, 0#, 1#, 0#)
    SetCustomView side
    If pose = 0 Then
        WriteBMP "Side_Lowest"
        SetCustomView front
        WriteBMP "Front"
        SetCustomView Array(0.707106781186548, -0.408248290463863, 0.577350269189626, 0.707106781186548, 0.408248290463863, -0.577350269189626, 0#, 0.816496580927726, 0.577350269189626)
        WriteBMP "Isometric"
        model.ViewZoomTo2 -0.14, -0.27, 1.23, 0.14, -0.07, 1.56
        WriteBMP "Top_Motor_Mount"
        model.ViewZoomtofit2
        model.ViewZoomTo2 -0.25, -0.24, 0, 0.25, 0.24, 0.21
        WriteBMP "Bottom_Flange_Detail"
    Else
        WriteBMP "Side_Highest"
    End If
End Sub

Private Sub CheckMotionDefinition()
    Dim f As SldWorks.Feature, q As SldWorks.DistanceMateFeatureData
    Set f = assembly.FeatureByName("Travel_Limit_0_to_600_mm")
    Must Not f Is Nothing, "travel limit not found"
    Must f.GetTypeName2 = "MateLimitDistanceDim", "invalid travel mate type"
    Set q = f.GetDefinition
    Must Abs(q.MinimumDistance) < 0.0000001 And Abs(q.MaximumDistance - 0.6) < 0.0000001, "wrong travel limits"
    WriteLog "Saved V3 travel mate interval 0..600 mm"
End Sub

Private Sub VerifySavedParts()
    Dim fso As Object, file As Object, d As SldWorks.ModelDoc2, p As SldWorks.PartDoc, density As String
    Dim mass As SldWorks.MassProperty, parts As Variant, shape As Variant, body As SldWorks.Body2
    Dim box As Variant, lo(2) As Double, hi(2) As Double, i As Long, v As Variant
    Set fso = CreateObject("Scripting.FileSystemObject")
    For Each file In fso.GetFolder(folder & "\Parts").Files
        If LCase$(fso.GetExtensionName(file.Name)) = "sldprt" And Left$(file.Name, 3) = "V3_" Then
            Set d = OpenModel(CStr(file.Path), 1, True)
            Set p = d
            CheckFeatures d
            Set mass = d.Extension.CreateMassProperty
            parts = p.GetBodies2(0, False)
            For i = 0 To 2
                lo(i) = 10#: hi(i) = -10#
            Next
            For Each shape In parts
                Set body = shape
                box = ExactBox(body)
                For i = 0 To 2
                    If box(i) < lo(i) Then lo(i) = box(i)
                    If box(i + 3) > hi(i) Then hi(i) = box(i + 3)
                Next
            Next
            WriteLog "PART " & file.Name & " material=" & p.GetMaterialPropertyName2(d.ConfigurationManager.ActiveConfiguration.Name, density) & " mass_kg=" & Format$(mass.Mass, "0.000000") & " bbox_mm=" & Format$((hi(0) - lo(0)) * 1000, "0.000") & "x" & Format$((hi(1) - lo(1)) * 1000, "0.000") & "x" & Format$((hi(2) - lo(2)) * 1000, "0.000")
            sw.CloseDoc d.GetTitle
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
    Must seen.Count >= 16, "wrong unique stored dependency count: " & seen.Count
    WriteLog "Stored dependency check: all dependencies are local V3 parts"
End Sub

Private Function PartPath(ByVal stem As String) As String
    PartPath = folder & "\Parts\V3_" & stem & ".SLDPRT"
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
    WriteLog "All assembly references point to V3 Parts"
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
    Must Left$(LCase$(d.GetPathName), Len(folder) + 1) = LCase$(folder & "\"), "refuse writing outside V3"
    ok = d.Save3(1, e, w)
    WriteLog "save native " & d.GetPathName & " status=" & ok & " error=" & e & " warning=" & w
    Must ok And e = 0, "native save error"
End Sub

Private Sub Must(ByVal condition As Boolean, ByVal detail As String)
    If CStr(condition) <> "True" Then Err.Raise 4101, "ColumnV3", detail
End Sub

Private Sub WriteLog(ByVal message As String)
    Print #logId, message
    Close #logId
    Open folder & "\verification_V3.txt" For Append As #logId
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

Private Sub RectangleXY(ByVal d As SldWorks.ModelDoc2, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double)
    Dim segments As Variant
    segments = d.SketchManager.CreateCornerRectangle(x0 / 1000, y0 / 1000, 0#, x1 / 1000, y1 / 1000, 0#)
    Must IsArray(segments), "rectangle sketch"
End Sub

Private Sub PolygonXY(ByVal d As SldWorks.ModelDoc2, ByVal q As Variant)
    Dim i As Long, j As Long, seg As SldWorks.SketchSegment
    d.SketchManager.AddToDB = True
    For i = 0 To UBound(q) Step 2
        j = (i + 2) Mod (UBound(q) + 1)
        Set seg = d.SketchManager.CreateLine(q(i) / 1000, q(i + 1) / 1000, 0#, q(j) / 1000, q(j + 1) / 1000, 0#)
        If seg Is Nothing Then d.SketchManager.AddToDB = False
        Must Not seg Is Nothing, "polygon sketch segment " & i
    Next
    d.SketchManager.AddToDB = False
End Sub

Private Sub CircleXY(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal r As Double)
    Dim seg As SldWorks.SketchSegment
    Set seg = d.SketchManager.CreateCircleByRadius(x / 1000, y / 1000, 0#, r / 1000)
    Must Not seg Is Nothing, "circle sketch"
End Sub

Private Sub ExtrudeXY(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal startMM As Double, ByVal depthMM As Double, ByVal merge As Boolean)
    Dim f As SldWorks.Feature, p As SldWorks.Feature, orientation As Variant
    Dim rev As Boolean, offsetReverse As Boolean, startType As Long
    Set p = Plane(d, 2)
    orientation = p.GetSpecificFeature2.Transform.ArrayData
    rev = orientation(8) < 0
    If startMM <> 0 Then startType = 3
    offsetReverse = rev Xor (startMM < 0)
    d.ClearSelection2 True
    Set f = d.FeatureManager.FeatureExtrusion3(True, False, rev, 0, 0, depthMM / 1000, 0#, False, False, False, False, 0#, 0#, False, False, False, False, merge, True, True, startType, Abs(startMM) / 1000, offsetReverse)
    Must Not f Is Nothing, "extrude " & name
    f.Name = name
    CheckFeatures d
End Sub

Private Function NewPart(ByVal stem As String) As SldWorks.ModelDoc2
    Const template As String = "C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_part.prtdot"
    If Len(Dir$(PartPath(stem))) > 0 Then
        Set NewPart = OpenModel(PartPath(stem), 1, False)
    Else
        Set NewPart = sw.NewDocument(template, 0, 0, 0)
        Must Not NewPart Is Nothing, "new V3 part " & stem
    End If
End Function

Private Sub SaveNew(ByVal d As SldWorks.ModelDoc2, ByVal stem As String)
    Dim e As Long, warn As Long, status As Boolean, p As SldWorks.PartDoc, cfg As String
    If Len(d.GetPathName) > 0 Then Exit Sub
    Set p = d
    cfg = d.ConfigurationManager.ActiveConfiguration.Name
    p.SetMaterialPropertyName2 cfg, "E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat", "AISI 1020"
    Must Len(Dir$(PartPath(stem))) = 0, "part output already exists " & stem
    status = d.Extension.SaveAs(PartPath(stem), 0, 1, Nothing, e, warn)
    Must status And e = 0, "save new part " & stem & " error " & e & ", warnings " & warn
End Sub

Private Sub RemoveFeature(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal optionalFeature As Boolean)
    Dim f As SldWorks.Feature, ok As Boolean
    If d.GetType = 2 Then
        Set f = assembly.FeatureByName(name)
    Else
        Set f = FindFeature(d, name)
    End If
    If f Is Nothing Then
        Must optionalFeature, "missing feature " & name
        Exit Sub
    End If
    d.ClearSelection2 True
    Must f.Select2(False, 0), "select " & name
    ok = d.Extension.DeleteSelection2(1)
    Must CStr(ok) = "True", "delete derived feature " & name
    d.ClearSelection2 True
End Sub

Private Function FindFeature(ByVal d As SldWorks.ModelDoc2, ByVal name As String) As SldWorks.Feature
    Dim f As SldWorks.Feature
    Set f = d.FirstFeature
    Do While Not f Is Nothing
        If f.Name = name Then
            Set FindFeature = f
            Exit Function
        End If
        Set f = f.GetNextFeature
    Loop
End Function

Private Sub StartXY(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.Feature
    d.ClearSelection2 True
    Set p = Plane(d, 2)
    Must p.Select2(False, 0), "select XY"
    d.SketchManager.InsertSketch True
End Sub

Private Function AddPart(ByVal name As String, ByVal xf As SldWorks.MathTransform) As SldWorks.Component2
    Dim files(0) As String, systems(0) As String, vf As Variant, vsys As Variant, vt As Variant, r As Variant
    files(0) = folder & "\Parts\" & name & ".SLDPRT"
    vf = files
    vsys = systems
    vt = xf.ArrayData
    r = assembly.AddComponents3((vf), (vt), (vsys))
    Must IsArray(r), "insert supporting part " & name
    Set AddPart = r(LBound(r))
    WriteLog "added " & name
End Function

Private Function Plane(ByVal docOrComponent As Object, ByVal axis As Long) As SldWorks.Feature
    Dim f As SldWorks.Feature, definition As SldWorks.RefPlane, t As Variant, xf As SldWorks.MathTransform
    Dim c As SldWorks.Component2, d As SldWorks.ModelDoc2
    If TypeOf docOrComponent Is SldWorks.Component2 Then
        Set c = docOrComponent
        Set f = c.FirstFeature
    Else
        Set d = docOrComponent
        Set f = d.FirstFeature
    End If
    Do While Not f Is Nothing
        If f.GetTypeName2 = "RefPlane" Then
            Set definition = f.GetSpecificFeature2
            Set xf = definition.Transform
            t = xf.ArrayData
            If Abs(t(6 + axis)) > 0.999 Then
                Set Plane = f
                Exit Function
            End If
        End If
        Set f = f.GetNextFeature
    Loop
    If Not c Is Nothing Then
        Must False, "missing " & c.Name2 & " reference plane axis " & axis
    Else
        Must False, "missing assembly reference plane axis " & axis
    End If
End Function

Private Function Transform(ByVal x As Double, ByVal y As Double, ByVal z As Double) As SldWorks.MathTransform
    Dim u As SldWorks.MathUtility, a(15) As Double, data As Variant
    Set u = sw.GetMathUtility
    a(0) = 1
    a(4) = 1
    a(8) = 1
    a(9) = x
    a(10) = y
    a(11) = z
    a(12) = 1
    data = a
    Set Transform = u.CreateTransform(data)
End Function

Private Function AddMate(ByVal first As Object, ByVal second As Object, ByVal mateType As Long, ByVal name As String, Optional ByVal dist As Double = 0#) As SldWorks.Feature
    Dim f As SldWorks.Feature, spec As Object, entities(1) As Object, ent As Variant
    WriteLog "Mate " & name
    Set entities(0) = first
    Set entities(1) = second
    ent = entities
    Set spec = assembly.CreateMateData(mateType)
    Must Not spec Is Nothing, "mate data " & name
    spec.EntitiesToMate = ent
    If mateType <> 16 Then spec.MateAlignment = 0
    If mateType = 5 Then
        spec.IsAdvancedMate = False
        spec.Distance = dist
        spec.FlipDimension = (name = "Guide_Offset_Y")
    End If
    Set f = assembly.CreateMate(spec)
    Must Not f Is Nothing, "create mate " & name
    f.Name = name
    Set AddMate = f
End Function

Private Sub SetCustomView(ByVal rotation As Variant)
    Dim v As SldWorks.ModelView, u As SldWorks.MathUtility, m As SldWorks.MathTransform, a(15) As Double, data As Variant, i As Long
    Set v = model.ActiveView
    Set u = sw.GetMathUtility
    For i = 0 To 8
        a(i) = rotation(i)
    Next
    a(12) = 1
    data = a
    Set m = u.CreateTransform(data)
    v.Orientation3 = m
    model.ViewZoomtofit2
End Sub

Private Sub WriteBMP(ByVal name As String)
    model.GraphicsRedraw2
    Must model.SaveBMP(folder & "\Screenshots\" & name & ".bmp", 2200, 1600), "capture " & name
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


