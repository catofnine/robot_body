Attribute VB_Name = "V3Interfaces"
Option Explicit

Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V3"
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String

Public Sub BuildInterfaces()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, top As SldWorks.Configuration
    Dim touched As Collection, part As Variant, i As Long, tags As Variant, poses As Variant
    Dim asmPath As String, nutBracket As SldWorks.Component2, carrier As SldWorks.Component2
    Dim priorDimensions As Boolean, restoreDimensions As Boolean
    Set sw = Application.SldWorks
    Set touched = New Collection
    logId = FreeFile
    Open folder & "\verification_V3.txt" For Append As #logId
    stage = "open isolated V3 document"
    asmPath = folder & "\Fixed_Column_V3.SLDASM"
    CheckStoredDependencies asmPath
    Set model = OpenModel(asmPath, 2, False)
    Set assembly = model
    tags = Array("V3_Lowest", "V3_Middle", "V3_Highest", "V3_Travel")
    poses = Array(0#, 0.3, 0.6, 0.3)
    For i = 0 To 3
        Set top = model.GetConfigurationByName(CStr(tags(i)))
        Must Not top Is Nothing, "missing V3 configuration"
        top.SuppressNewComponentModels = False
        top.SuppressNewFeatures = False
    Next
    GoConfig "V3_Travel"
    VerifyPaths
    priorDimensions = sw.GetUserPreferenceToggle(10)
    restoreDimensions = True
    sw.SetUserPreferenceToggle 10, False

    stage = "box core and rail datum strips"
    Set d = OpenModel(PartPath("02_Column"), 1, False)
    BuildColumn d
    touched.Add d

    stage = "catalog-envelope rail profiles"
    For Each part In Array("03_Rail_Left", "04_Rail_Right")
        Set d = OpenModel(PartPath(CStr(part)), 1, False)
        BuildRail d
        touched.Add d
    Next

    WriteLog "Guide and block geometry uses dimensional envelope with swept relief; OEM runner raceways and mounting holes not modeled."
    stage = "four HGH25CA moving envelopes"
    For Each part In Array("07_Block_Lower_Left", "08_Block_Upper_Left", "09_Block_Lower_Right", "10_Block_Upper_Right")
        Set d = OpenModel(PartPath(CStr(part)), 1, False)
        BuildBlock d
        touched.Add d
    Next

    stage = "move carrier and torso 10 mm forward"
    Set d = OpenModel(PartPath("06_Carrier"), 1, False)
    ReplaceBox d, "Carrier_338x24x450", -169, -22, 169, 2, 150, 450
    touched.Add d
    Set d = OpenModel(PartPath("12_Torso_Interface"), 1, False)
    ReplaceBox d, "Torso_300x24x200", -150, -22, 150, 2, 0, 200
    touched.Add d

    stage = "manufacturer nut envelope"
    Set d = OpenModel(PartPath("11_Nut"), 1, False)
    BuildNut d
    touched.Add d

    stage = "nut bracket with perpendicular flange seat"
    Set d = NewPart("17_Nut_Bracket")
    BuildNutBracket d
    SaveNew d, "17_Nut_Bracket"
    touched.Add d

    stage = "front gusset mate positions and nut bracket attachment"
    Set model = OpenModel(asmPath, 2, False)
    Set assembly = model
    GoConfig "V3_Travel"
    MoveGusset "Fixed_Front_Gusset_Right", 1
    MoveGusset "Fixed_Front_Gusset_Left", -1
    Set carrier = FindComponent("06_Carrier", 1)
    If LocateComponent("17_Nut_Bracket", 1) Is Nothing Then
        Set nutBracket = AddPart("V3_17_Nut_Bracket", Transform(0, -0.161, 0.65))
        AddMate carrier, nutBracket, 16, "Rigid_V3_Nut_Bracket"
    End If

    stage = "rebuild and interference checks before phase 2 save"
    For i = 0 To 3
        GoConfig CStr(tags(i))
        VerifyPaths
        VerifyCount 20, CStr(tags(i))
        CheckAssembly FindComponent("06_Carrier", 1), CDbl(poses(i)), "V3_INTERFACES " & CStr(tags(i))
    Next
    MeasureClearances

    stage = "save verified phase 2 geometry"
    For Each part In touched
        Set d = part
        CheckFeatures d
        SaveNative d
    Next
    GoConfig "V3_Travel"
    SaveNative model
    WriteLog "V3 PHASE 2 COMPLETE"
    GoTo Cleanup
Failed:
    If logId > 0 Then WriteLog "V3 INTERFACES ERROR stage=" & stage & " number=" & Err.Number & " description=" & Err.Description
Cleanup:
    On Error Resume Next
    If restoreDimensions Then sw.SetUserPreferenceToggle 10, priorDimensions
    If logId > 0 Then Close #logId
End Sub

Private Sub BuildColumn(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.PartDoc, database As String, actual As String, cfg As String
    If FindFeature(d, "V3_Core_325x225") Is Nothing Then
        RemoveFeature d, "V21_Core", False
        StartXY d
        EditRectangle d, 0, 0, 0.325, 0.225, "Clear_Width", "Clear_Depth"
        CutThrough d, "V3_Core_325x225", False
    End If
    If FindFeature(d, "V3_Rail_Mounting_Strips") Is Nothing Then
        StartXY d
        PolygonXY d, Array(-143, -125, -97, -125, -97, -158, -131.5, -158, -131.5, -162, -143, -162)
        RectangleXY d, 97, -158, 143, -125
        ExtrudeXY d, "V3_Rail_Mounting_Strips", 45, 1210, False
    End If
    Set p = d
    cfg = d.ConfigurationManager.ActiveConfiguration.Name
    p.SetMaterialPropertyName2 cfg, folder & "\V3_Structural_Materials.sldmat", "S355NH"
    actual = p.GetMaterialPropertyName2(cfg, database)
    Must actual = "S355NH", "column material could not be applied: " & actual
    CheckFeatures d
End Sub

Private Sub BuildRail(ByVal d As SldWorks.ModelDoc2)
    If Not d.GetActiveSketch2 Is Nothing Then d.SketchManager.InsertSketch True
    ReplaceBox d, "HGR25R_Geometry", -11.5, -45, 11.5, -23, 0, 1200
    CheckFeatures d
End Sub

Private Sub BuildBlock(ByVal d As SldWorks.ModelDoc2)
    If FindFeature(d, "HGH25CA_48x84") Is Nothing Then
        RemoveFeature d, "Envelope", False
        StartXY d
        PolygonXY d, Array(-24, -31.5, 24, -31.5, 24, 2.5, 11.6, 2.5, 11.6, -13.6, -11.6, -13.6, -11.6, 2.5, -24, 2.5)
        ExtrudeXY d, "HGH25CA_48x84", -2, 84, True
    End If
    CheckFeatures d
End Sub

Private Sub BuildNut(ByVal d As SldWorks.ModelDoc2)
    If FindFeature(d, "FSCEW_Flange_62") Is Nothing Then
        RemoveFeature d, "Envelope", False
        StartXY d
        CircleXY d, 0, 0, 31
        CircleXY d, 0, 0, 12.65
        NutBoltPattern d
        ExtrudeXY d, "FSCEW_Flange_62", 0, 10, True
        StartXY d
        CircleXY d, 0, 0, 20
        CircleXY d, 0, 0, 12.65
        ExtrudeXY d, "FSCEW_Body_40", 10, 54, True
    End If
    CheckFeatures d
End Sub

Private Sub BuildNutBracket(ByVal d As SldWorks.ModelDoc2)
    If FindFeature(d, "Axial_Flange_Seat") Is Nothing Then
        StartXY d
        RectangleXY d, -40, -37, 40, 33
        CircleXY d, 0, 0, 20.5
        NutBoltPattern d
        ExtrudeXY d, "Axial_Flange_Seat", -12, 12, True
        StartXY d
        RectangleXY d, -40, -37, 40, -32
        ExtrudeXY d, "Carrier_Mounting_Web", 0, 35, True
    End If
    CheckFeatures d
End Sub

Private Sub NutBoltPattern(ByVal d As SldWorks.ModelDoc2)
    Dim angle As Variant, rad As Double
    For Each angle In Array(22.5, 67.5, 112.5, 157.5, 247.5, 292.5)
        rad = CDbl(angle) * 3.14159265358979 / 180#
        CircleXY d, 25.5 * Cos(rad), 25.5 * Sin(rad), 3.3
    Next
End Sub

Private Sub ReplaceBox(ByVal d As SldWorks.ModelDoc2, ByVal feature As String, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double, ByVal z As Double, ByVal h As Double)
    If Not FindFeature(d, feature) Is Nothing Then Exit Sub
    RemoveFeature d, "Envelope", False
    StartXY d
    EditRectangle d, (x0 + x1) / 2000, (y0 + y1) / 2000, (x1 - x0) / 1000, (y1 - y0) / 1000, "Width", "Depth"
    ExtrudeXY d, feature, z, h, True
End Sub

Private Sub MoveGusset(ByVal mateName As String, ByVal side As Long)
    Dim previous As SldWorks.Feature, gusset As SldWorks.Component2, column As SldWorks.Component2
    Dim index As Long, t As SldWorks.MathTransform, data As Variant, utility As SldWorks.MathUtility
    Dim item As Variant, candidate As SldWorks.Component2, p As Variant
    If Not assembly.FeatureByName("V3_" & mateName) Is Nothing Then Exit Sub
    For Each item In assembly.GetComponents(True)
        Set candidate = item
        If StrComp(candidate.GetPathName, PartPath("16_Front_Gusset"), vbTextCompare) = 0 Then
            Set t = candidate.Transform2
            data = t.ArrayData
            If data(9) * side > 0 Then
                Set gusset = candidate
                Exit For
            End If
        End If
    Next
    Must Not gusset Is Nothing, "missing front gusset"
    Set column = FindComponent("02_Column", 1)
    RemoveFeature model, mateName, False
    data(9) = IIf(side > 0, 0.168, -0.158)
    Set utility = sw.GetMathUtility
    Set t = utility.CreateTransform(data)
    gusset.Transform2 = t
    AddMate column, gusset, 16, "V3_" & mateName
    CheckFeatures model
End Sub

Private Sub MeasureClearances()
    Dim n As SldWorks.Component2, c As SldWorks.Component2, b As SldWorks.Component2
    Dim gn As Variant, cn As Variant, bn As Variant
    Set n = FindComponent("11_Nut", 1)
    Set c = FindComponent("06_Carrier", 1)
    Set b = FindComponent("09_Block_Lower_Right", 1)
    gn = n.GetBox(False, False)
    cn = c.GetBox(False, False)
    bn = b.GetBox(False, False)
    Must Abs((gn(1) - cn(4)) * 1000 - 6) < 0.05, "nut flange Y clearance"
    Must Abs((0.158 - bn(3)) * 1000 - 14) < 0.05, "guide block clearance"
    WriteLog "V3 nominal measured boxes: nut flange Y gap 6 mm; front-gusset to sliding block X gap 14 mm."
End Sub

Private Sub RectangleXY(ByVal d As SldWorks.ModelDoc2, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double)
    Dim segments As Variant
    segments = d.SketchManager.CreateCornerRectangle(x0 / 1000, y0 / 1000, 0#, x1 / 1000, y1 / 1000, 0#)
    Must IsArray(segments), "rectangle sketch"
End Sub

Private Sub PolygonXY(ByVal d As SldWorks.ModelDoc2, ByVal q As Variant)
    Dim i As Long, j As Long, seg As SldWorks.SketchSegment
    For i = 0 To UBound(q) Step 2
        j = (i + 2) Mod (UBound(q) + 1)
        Set seg = d.SketchManager.CreateLine(q(i) / 1000, q(i + 1) / 1000, 0#, q(j) / 1000, q(j + 1) / 1000, 0#)
        Must Not seg Is Nothing, "polygon sketch"
    Next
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

Private Sub EditRectangle(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal w As Double, ByVal dep As Double, ByVal wn As String, ByVal dn As String)
    Dim v As Variant, q As Variant, seg As SldWorks.SketchSegment, line As SldWorks.SketchLine, a As SldWorks.SketchPoint, b As SldWorks.SketchPoint
    Dim xset As Boolean, yset As Boolean, sk As SldWorks.SketchManager
    Set sk = d.SketchManager
    v = sk.CreateCenterRectangle(x, y, 0, x + w / 2, y + dep / 2, 0)
    Must IsArray(v), "rectangle " & wn
    For Each q In v
        Set seg = q
        If seg.GetType = 0 And Not seg.ConstructionGeometry Then
            Set line = seg
            Set a = line.GetStartPoint2
            Set b = line.GetEndPoint2
            If Abs(a.X - b.X) > Abs(a.Y - b.Y) Then
                If Not xset Then ConstrainSize d, seg, wn, w, x, y + dep / 2 + 0.015
                xset = True
            Else
                If Not yset Then ConstrainSize d, seg, dn, dep, x + w / 2 + 0.015, y
                yset = True
            End If
        End If
    Next
End Sub

Private Sub CutThrough(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal reversed As Boolean)
    Dim ft As SldWorks.Feature
    d.ClearSelection2 True
    Set ft = d.FeatureManager.FeatureCut4(True, False, reversed, 1, 0, 0.01, 0.01, False, False, False, False, 0#, 0#, False, False, False, False, False, True, True, False, False, False, 0, 0#, False, False)
    If ft Is Nothing Then
        Set ft = d.FeatureManager.FeatureCut4(True, False, Not reversed, 1, 0, 0.01, 0.01, False, False, False, False, 0#, 0#, False, False, False, False, False, True, True, False, False, False, 0, 0#, False, False)
    End If
    Must Not ft Is Nothing, "create through cut " & name
    ft.Name = name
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

Private Sub ConstrainSize(ByVal d As Object, ByVal seg As Object, ByVal name As String, ByVal value As Double, ByVal x As Double, ByVal y As Double)
    Dim dd As Object, dimn As Object
    d.ClearSelection2 True
    Must seg.Select4(False, Nothing), "select profile entity " & name
    Set dd = d.AddDimension2(x, y, 0#)
    Must Not dd Is Nothing, "create sketch dimension " & name
    Set dimn = dd.GetDimension2(0)
    dimn.Name = name
    If Abs(dimn.SystemValue - value) > 0.00000001 Then dimn.SystemValue = value
    d.ClearSelection2 True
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


