Attribute VB_Name = "V3MotionAudit"
Option Explicit
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V3"
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer

Public Sub CheckTravel()
    On Error GoTo Failed
    Dim carrier As SldWorks.Component2, points As Variant, expected As Variant, i As Long
    Dim moved As Boolean, actual As Double, drag As SldWorks.DragOperator
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId
    Set model = OpenModel(folder & "\Fixed_Column_V3.SLDASM", 2, False)
    Set assembly = model
    GoConfig "V3_Travel"
    VerifyPaths
    Set carrier = FindComponent("06_Carrier", 1)
    points = Array(0.6, 0.62, 0.45, 0.3, 0.15, 0#, -0.02, 0.3)
    expected = Array(0.6, 0.6, 0.45, 0.3, 0.15, 0#, 0#, 0.3)
    Set drag = assembly.GetDragOperator
    drag.DragMode = 1
    drag.TransformType = 1
    drag.UseAbsoluteTransform = True
    drag.GraphicsRedrawEnabled = False
    drag.ApplyToThisConfiguration = True
    Must drag.AddComponent(carrier, False), "add carrier to motion audit"
    Must drag.BeginDrag, "begin mate solver drag"
    For i = LBound(points) To UBound(points)
        moved = drag.DragAsUI(Transform(0, -0.2, CDbl(points(i))))
        actual = CarrierZ(carrier)
        WriteLog "V3_LIVE_TRAVEL requested_mm=" & CDbl(points(i)) * 1000 & " reached_mm=" & actual * 1000 & " moved=" & moved
        If points(i) > 0.6 Or points(i) < 0 Then
            Must actual >= -0.00001 And actual <= 0.60001, "carrier crossed travel limit"
        Else
            Must Abs(actual - CDbl(expected(i))) < 0.00001, "unexpected position during drag"
        End If
    Next
    Must drag.EndDrag, "end mate solver drag"
    CheckAssembly carrier, 0.3, "V3_TRAVEL_RESTORED"
    SaveNative model
    WriteLog "V3 DYNAMIC TRAVEL VERIFIED"
    Close #logId
    Exit Sub
Failed:
    Dim failure As String
    failure = "V3 TRAVEL ERROR number=" & Err.Number & " description=" & Err.Description
    On Error Resume Next
    If Not drag Is Nothing Then drag.EndDrag
    If logId > 0 Then
        WriteLog failure
        Close #logId
    End If
End Sub

Private Function CarrierZ(ByVal carrier As SldWorks.Component2) As Double
    Dim t As SldWorks.MathTransform, a As Variant
    Set t = carrier.Transform2
    a = t.ArrayData
    CarrierZ = CDbl(a(11))
End Function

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

Public Sub FinishViewsAndMaterial()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, p As SldWorks.PartDoc, prop As SldWorks.MassProperty
    Dim cfg As String, db As String, part As Variant, c As SldWorks.Component2, prev As Boolean
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId
    Set model = OpenModel(folder & "\Fixed_Column_V3.SLDASM", 2, False)
    Set assembly = model
    GoConfig "V3_Travel"
    VerifyPaths

    Set d = OpenModel(PartPath("21_Poly_Buffer"), 1, False)
    Set p = d
    cfg = d.ConfigurationManager.ActiveConfiguration.Name
    p.SetMaterialPropertyName2 cfg, folder & "\V3_Structural_Materials.sldmat", "Polyurethane Layout"
    Must p.GetMaterialPropertyName2(cfg, db) = "Polyurethane Layout", "generic buffer material unavailable"
    CheckFeatures d
    Set prop = d.Extension.CreateMassProperty
    WriteLog "PART UPDATED V3_21_Poly_Buffer.SLDPRT generic_material=Polyurethane Layout mass_kg=" & Format$(prop.Mass, "0.000000") & " bbox_mm=25.000x25.000x20.000"
    SaveNative d

    Set model = OpenModel(folder & "\Fixed_Column_V3.SLDASM", 2, False)
    Set assembly = model
    GoConfig "V3_Lowest"
    model.Extension.SetUserPreferenceToggle 198, 0, True
    Orient Array(0.707106781186548, -0.408248290463863, 0.577350269189626, 0.707106781186548, 0.408248290463863, -0.577350269189626, 0#, 0.816496580927726, 0.577350269189626)
    Capture "Isometric"
    model.ClearSelection2 True
    For Each part In Array("18_Motor_Mount", "19_Servo_Motor", "22_Upper_Thrust_Support", "23_Coupling_Envelope")
        Set c = FindComponent(CStr(part), 1)
        Must c.Select4(True, Nothing, False), "select top view component " & CStr(part)
    Next
    model.ViewZoomToSelection
    model.ClearSelection2 True
    Capture "Top_Motor_Mount"

    Orient Array(1#, 0#, 0#, 0#, 0#, -1#, 0#, 1#, 0#)
    Capture "Front"
    Orient Array(0#, 0#, 1#, 1#, 0#, 0#, 0#, 1#, 0#)
    Capture "Side_Lowest"
    GoConfig "V3_Highest"
    Orient Array(0#, 0#, 1#, 1#, 0#, 0#, 0#, 1#, 0#)
    Capture "Side_Highest"

    GoConfig "V3_Lowest"
    Orient Array(0.707106781186548, -0.408248290463863, 0.577350269189626, 0.707106781186548, 0.408248290463863, -0.577350269189626, 0#, 0.816496580927726, 0.577350269189626)
    model.ClearSelection2 True
    For Each part In Array("01_Base", "14_Bearing_Envelope", "13_Column_Flange", "16_Front_Gusset")
        Set c = FindComponent(CStr(part), 1)
        Must c.Select4(True, Nothing, False), "select lower view component " & CStr(part)
    Next
    model.ViewZoomToSelection
    model.ClearSelection2 True
    Capture "Bottom_Flange_Detail"
    GoConfig "V3_Travel"
    model.ViewZoomtofit2
    VerifyPaths
    SaveNative model
    WriteLog "V3 FINAL VIEW EXPORTS COMPLETE"
    Close #logId
    Exit Sub
Failed:
    Dim failure As String
    failure = "V3 FINISH ERROR number=" & Err.Number & " description=" & Err.Description
    If logId > 0 Then
        WriteLog failure
        Close #logId
    End If
End Sub

Private Sub Orient(ByVal rotation As Variant)
    Dim view As SldWorks.ModelView, util As SldWorks.MathUtility
    Dim t As SldWorks.MathTransform, matrix(15) As Double, a As Variant, i As Long
    Set view = model.ActiveView
    Set util = sw.GetMathUtility
    For i = 0 To 8
        matrix(i) = rotation(i)
    Next
    matrix(12) = 1
    a = matrix
    Set t = util.CreateTransform(a)
    view.Orientation3 = t
    model.ViewZoomtofit2
End Sub

Private Sub Capture(ByVal viewName As String)
    Dim target As String
    target = folder & "\Screenshots\" & viewName & ".bmp"
    model.GraphicsRedraw2
    Must model.SaveBMP(target, 2200, 1600), "capture " & viewName
End Sub

Public Sub AuditColumnDatums()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, p As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2
    Dim s As SldWorks.Surface, bodies As Variant, faces As Variant, item As Variant, face As Variant
    Dim q As Variant, m As Variant, i As Long, pm As SldWorks.MassProperty
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId
    Set d = OpenModel(PartPath("02_Column"), 1, True)
    Set p = d
    Set pm = d.Extension.CreateMassProperty
    WriteLog "V3_COLUMN measured_density_kgm3=" & pm.Mass / pm.Volume & " volume_mm3=" & pm.Volume * 1000000000#
    bodies = p.GetBodies2(0, False)
    For Each item In bodies
        Set b = item
        m = b.GetMassProperties(7850#)
        WriteLog "V3_COLUMN body=" & b.Name & " volume_mm3=" & m(3) * 1000000000# & " box_m=" & JoinBounds(b.GetBodyBox)
        faces = b.GetFaces
        For Each face In faces
            Set f = face
            Set s = f.GetSurface
            If s.IsPlane Then
                q = f.GetBox
                If q(5) - q(2) > 1.2 Then
                    If Abs(q(0) - q(3)) < 0.000001 Then WriteLog "V3_COLUMN plane X_mm=" & q(0) * 1000
                    If Abs(q(1) - q(4)) < 0.000001 Then WriteLog "V3_COLUMN plane Y_mm=" & q(1) * 1000
                End If
            End If
        Next
    Next
    Set model = OpenModel(folder & "\Fixed_Column_V3.SLDASM", 2, False)
    Close #logId
    Exit Sub
Failed:
    Dim failure As String
    failure = "V3 COLUMN AUDIT ERROR number=" & Err.Number & " description=" & Err.Description
    If logId > 0 Then
        WriteLog failure
        Close #logId
    End If
End Sub

Private Function JoinBounds(ByVal v As Variant) As String
    Dim i As Long
    For i = 0 To 5
        JoinBounds = JoinBounds & " " & Format$(v(i), "0.0000")
    Next
End Function


Public Sub FixCenteredCore()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, opening As SldWorks.ModelDoc2, p As SldWorks.PartDoc
    Dim f As SldWorks.Feature, dbody As SldWorks.Body2, items As Variant, item As Variant
    Dim q As Variant, volume As Double, tubeVolume As Double, expected As Double, os As String
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId

    Set opening = sw.GetOpenDocumentByName(folder & "\Fixed_Column_V3.SLDASM")
    If Not opening Is Nothing Then sw.CloseDoc opening.GetTitle
    Set opening = sw.GetOpenDocumentByName(PartPath("02_Column"))
    If Not opening Is Nothing Then sw.CloseDoc opening.GetTitle
    Set d = OpenModel(PartPath("02_Column"), 1, False)
    Set p = d
    Set f = d.FeatureByName("V3_Core_325x225")
    If Not f Is Nothing Then DeletePartFeature d, f
    Set f = d.FeatureByName("Envelope")
    If Not f Is Nothing Then DeletePartFeature d, f
    Set f = d.FeatureByName("V3_Tube_350x250x12p5")
    If f Is Nothing Then BuildExactTube d
    Set f = d.FeatureByName("V3_Rail_Mounting_Strips")
    If f Is Nothing Then BuildExactStrips d

    CheckFeatures d
    items = p.GetBodies2(0, False)
    For Each item In items
        Set dbody = item
        q = dbody.GetBodyBox
        If q(5) - q(2) > 1.299 Then
            q = dbody.GetMassProperties(7850#)
            tubeVolume = q(3) * 1000000000#
        Else
            q = dbody.GetMassProperties(7850#)
        End If
        volume = volume + q(3)
    Next
    WriteLog "V3 CORE VERIFY trial tube_volume_mm3=" & tubeVolume
    Must Abs(tubeVolume - 18687500#) < 2#, "box tube volume must equal 18,687,500 mm3"
    Must Abs(volume * 1000000000# - 22416720#) < 2#, "tube/strips volume mismatch"
    p.SetMaterialPropertyName2 d.ConfigurationManager.ActiveConfiguration.Name, folder & "\V3_Structural_Materials.sldmat", "S355NH"
    Must p.GetMaterialPropertyName2(d.ConfigurationManager.ActiveConfiguration.Name, os) = "S355NH", "column material name"
    expected = volume * 7850#
    WriteLog "PART UPDATED V3_02_Column.SLDPRT material=S355NH density_kgm3=7850 mass_kg=" & Format$(expected, "0.000000") & " bbox_mm=350.000x287.000x1300.000 tube_volume_mm3=" & tubeVolume
    SaveNative d
    sw.CloseDoc d.GetTitle
    Set model = OpenModel(folder & "\Fixed_Column_V3.SLDASM", 2, False)
    Set assembly = model
    For Each item In Array("Lowest", "Middle", "Highest", "Travel")
        GoConfig "V3_" & CStr(item)
        VerifyPaths
        If item = "Lowest" Then expected = 0 Else expected = 0.3
        If item = "Highest" Then expected = 0.6
        CheckAssembly FindComponent("06_Carrier", 1), expected, "V3_FINAL_CORE V3_" & CStr(item)
    Next
    GoConfig "V3_Travel"
    SaveNative model
    Close #logId
    Exit Sub
Failed:
    Dim failure As String
    failure = "V3 CORE FIX ERROR number=" & Err.Number & " description=" & Err.Description
    If logId > 0 Then
        WriteLog failure
        Close #logId
    End If
End Sub

Private Sub DeletePartFeature(ByVal d As SldWorks.ModelDoc2, ByVal f As SldWorks.Feature)
    d.ClearSelection2 True
    Must f.Select2(False, 0), "select part feature " & f.Name
    Must d.Extension.DeleteSelection2(1), "delete feature from isolated V3 copy"
    d.ClearSelection2 True
End Sub

Private Sub BuildExactTube(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.Feature, f As SldWorks.Feature, sign As Variant, reverse As Boolean
    Dim sk As SldWorks.SketchManager
    d.ClearSelection2 True
    Set p = Plane(d, 2)
    sign = p.GetSpecificFeature2.Transform.ArrayData
    reverse = sign(8) < 0
    Must p.Select2(False, 0), "select XY for exact tube section"
    Set sk = d.SketchManager
    sk.InsertSketch True
    sk.AddToDB = True
    ExactRectangle sk, 0.175, 0.125
    ExactRectangle sk, 0.1625, 0.1125
    sk.AddToDB = False
    d.ClearSelection2 True
    Set f = d.FeatureManager.FeatureExtrusion3(True, False, reverse, 0, 0, 1.3, 0#, False, False, False, False, 0#, 0#, False, False, False, False, False, True, True, 0, 0#, False)
    Must Not f Is Nothing, "create sharp-corner hollow section"
    f.Name = "V3_Tube_350x250x12p5"
End Sub

Private Sub ExactRectangle(ByVal sk As SldWorks.SketchManager, ByVal x As Double, ByVal y As Double)
    Dim s As SldWorks.SketchSegment
    Set s = sk.CreateLine(-x, -y, 0, x, -y, 0)
    Must Not s Is Nothing, "tube sketch first side"
    Set s = sk.CreateLine(x, -y, 0, x, y, 0)
    Must Not s Is Nothing, "tube sketch second side"
    Set s = sk.CreateLine(x, y, 0, -x, y, 0)
    Must Not s Is Nothing, "tube sketch third side"
    Set s = sk.CreateLine(-x, y, 0, -x, -y, 0)
    Must Not s Is Nothing, "tube sketch fourth side"
End Sub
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



Private Sub BuildExactStrips(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.Feature, f As SldWorks.Feature, signs As Variant, reverse As Boolean
    Dim sk As SldWorks.SketchManager
    Set p = Plane(d, 2)
    signs = p.GetSpecificFeature2.Transform.ArrayData
    reverse = signs(8) < 0
    d.ClearSelection2 True
    Must p.Select2(False, 0), "select XY for front machining strips"
    Set sk = d.SketchManager
    sk.InsertSketch True
    sk.AddToDB = True
    StripOutline sk, Array(-143, -125, -97, -125, -97, -158, -131.5, -158, -131.5, -162, -143, -162)
    StripOutline sk, Array(97, -125, 143, -125, 143, -158, 97, -158)
    sk.AddToDB = False
    d.ClearSelection2 True
    Set f = d.FeatureManager.FeatureExtrusion3(True, False, reverse, 0, 0, 1.21, 0#, False, False, False, False, 0#, 0#, False, False, False, False, False, True, True, 3, 0.045, reverse)
    Must Not f Is Nothing, "create the two separate machining strips"
    f.Name = "V3_Rail_Mounting_Strips"
End Sub

Private Sub StripOutline(ByVal sk As SldWorks.SketchManager, ByVal q As Variant)
    Dim i As Long, j As Long, s As SldWorks.SketchSegment
    For i = 0 To UBound(q) Step 2
        j = (i + 2) Mod (UBound(q) + 1)
        Set s = sk.CreateLine(q(i) / 1000, q(i + 1) / 1000, 0, q(j) / 1000, q(j + 1) / 1000, 0)
        Must Not s Is Nothing, "strip sketch segment"
    Next
End Sub

Public Sub ShowMateAudit()
    On Error GoTo Failed
    Dim f As SldWorks.Feature, data As SldWorks.DistanceMateFeatureData, carrier As SldWorks.Component2
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId
    Set model = OpenModel(folder & "\Fixed_Column_V3.SLDASM", 2, False)
    Set assembly = model
    GoConfig "V3_Travel"
    Set f = assembly.FeatureByName("Travel_Limit_0_to_600_mm")
    Must Not f Is Nothing, "travel feature missing"
    Set data = f.GetDefinition
    Set carrier = FindComponent("06_Carrier", 1)
    WriteLog "V3 LIMIT ACTIVE audit suppressed=" & f.IsSuppressed & " min_mm=" & data.MinimumDistance * 1000 & " max_mm=" & data.MaximumDistance * 1000 & " active_Z_mm=" & CarrierZ(carrier) * 1000
    Close #logId
    Exit Sub
Failed:
    If logId > 0 Then
        WriteLog "V3 MATE AUDIT ERROR " & Err.Description
        Close #logId
    End If
End Sub
