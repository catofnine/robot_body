Attribute VB_Name = "V4Assembly"
Option Explicit
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"

Public Sub Integrate()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, arm As SldWorks.ModelDoc2
    Dim c As SldWorks.Component2, carrier As SldWorks.Component2, shoulder As SldWorks.Component2
    Dim t As SldWorks.MathTransform, datum As Variant, side As Long, f As SldWorks.Feature
    Dim tag As Variant, cfg As SldWorks.Configuration
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V4.txt" For Append As #logId
    stage = "open V4 and repair inherited moving locks"
    Set model = OpenModel(folder & "\Fixed_Column_V4.SLDASM",2,False)
    Set assembly = model
    VerifyPaths
    For Each tag In Array("Lowest","Middle","Highest","Travel")
        Set cfg = model.GetConfigurationByName("V4_" & CStr(tag))
        Must Not cfg Is Nothing, "missing V4 configuration"
        cfg.SuppressNewComponentModels = False
        cfg.SuppressNewFeatures = False
    Next
    GoConfig "V4_Middle"
    Set carrier = FindComponent("06_Carrier",1)
    RepairLock carrier, "07_Block_Lower_Left",1,"V21_Rigid_07_Block_Lower_Left",-0.12,-0.1665,0.47
    RepairLock carrier, "08_Block_Upper_Left",1,"V21_Rigid_08_Block_Upper_Left",-0.12,-0.1665,0.81
    RepairLock carrier, "09_Block_Lower_Right",1,"V21_Rigid_09_Block_Lower_Right",0.12,-0.1665,0.47
    RepairLock carrier, "10_Block_Upper_Right",1,"V21_Rigid_10_Block_Upper_Right",0.12,-0.1665,0.81
    RepairLock carrier, "11_Nut",1,"Rigid_11_Nut",0,-0.161,0.65
    RepairLock carrier, "12_Torso_Interface",1,"Rigid_12_Torso_Interface",0,-0.224,0.58
    RepairLock carrier, "17_Nut_Bracket",1,"Rigid_V3_Nut_Bracket",0,-0.161,0.65
    RepairLock carrier, "20_Fall_Arrestor",1,"V3_Rigid_Brake_Left",-0.12,-0.158,0.68
    RepairLock carrier, "20_Fall_Arrestor",2,"V3_Rigid_Brake_Right",0.12,-0.158,0.68
    For Each tag In Array("Lowest","Middle","Highest","Travel")
        GoConfig "V4_" & CStr(tag)
        CheckFeatures model
        ReportClashes "V4_REPAIRED " & CStr(tag)
        CheckMotionGroup CStr(tag)
    Next
    GoConfig "V4_Travel"
    SaveNative model

    stage = "retrieve xArm7 mating datum"
    Set arm = OpenModel(PartPath("24_xArm7_XS1305"),1,False)
    datum = ArmDatum(arm)
    stage = "build 420 mm shoulder plate"
    Set d = NewPart("22_Shoulder_Bracket")
    BuildShoulder d
    SaveNewPart d,"22_Shoulder_Bracket","7075-T6 (SN)"

    stage = "build 3.5 kg end load accounting blocks"
    Set d = NewPart("25_End_Load_3p5kg")
    If FindFeature(d,"V4_EndLoad_Prism") Is Nothing Then
        StartXY d
        RectangleXY d,-30,-30,30,30
        ExtrudeXY d,"V4_EndLoad_Prism",0,30,True
    End If
    SaveNewPart d,"25_End_Load_3p5kg","AISI 1020"
    MarkMass d,3.5,"Approved per-arm end load inclusive of tool; geometry is an equivalent prism."

    stage = "install shoulder plate and two source-pose xArm7 instances"
    Set model = OpenModel(folder & "\Fixed_Column_V4.SLDASM",2,False)
    Set assembly = model
    GoConfig "V4_Travel"
    Set carrier = FindComponent("06_Carrier",1)
    Set shoulder = LocateComponent("22_Shoulder_Bracket",1)
    If shoulder Is Nothing Then
        Set shoulder = AddPart("V4_22_Shoulder_Bracket",Transform(0,-0.246,0.708))
        Set f = AddMate(carrier,shoulder,16,"V4_Rigid_Shoulder")
    End If
    RepairLock carrier, "22_Shoulder_Bracket",1,"V4_Rigid_Shoulder",0,-0.246,0.708
    For side = -1 To 1 Step 2
        Set c = LocateComponent("24_xArm7_XS1305",(side+3)/2)
        If c Is Nothing Then
            Set t = ArmMountTransform(datum, CDbl(side) * 0.21, -0.334, 0.73)
            Set c = AddPart("V4_24_xArm7_XS1305",t)
            Set f = AddMate(shoulder,c,16,"V4_Rigid_xArm_" & CStr(side))
        End If
    Next

    stage = "rebuild and inspect all source-pose configurations"
    For Each tag In Array("Lowest","Middle","Highest","Travel")
        GoConfig "V4_" & CStr(tag)
        VerifyPaths
        CheckFeatures model
        ReportClashes "V4_XARM7_SOURCE_POSE " & CStr(tag)
        CheckMotionGroup CStr(tag)
        If tag = "Lowest" Or tag = "Highest" Then CaptureAngles CStr(tag)
    Next
    GoConfig "V4_Travel"
    SetV4Iso
    SaveNative model
    WriteLog "V4 xArm7 source-pose installation saved. Optional articulated pose and detailed gas routing require distinct verification."
    Close #logId
    Exit Sub
Failed:
    Dim message As String
    message = "V4 INTEGRATION ERROR " & stage & " " & Err.Number & " " & Err.Description
    If logId > 0 Then
        WriteLog message
        Close #logId
    End If
End Sub

Private Sub RepairLock(ByVal anchor As SldWorks.Component2, ByVal stem As String, ByVal occurrence As Long, ByVal oldMate As String, ByVal x As Double, ByVal y As Double, ByVal z As Double)
    Dim f As SldWorks.Feature, c As SldWorks.Component2
    Dim current As String, name As String, q As Variant
    name = "V4_MovingFix_" & stem & "_" & occurrence
    Set c = FindComponent(stem,occurrence)
    q = c.Transform2.ArrayData
    If Not assembly.FeatureByName(name) Is Nothing Then
        If Abs(q(9)-x)+Abs(q(10)-y)+Abs(q(11)-z)<0.00001 Then Exit Sub
        RemoveFeature model, name, False
    End If
    If Not assembly.FeatureByName(oldMate) Is Nothing Then
        RemoveFeature model, oldMate, False
    ElseIf Not assembly.FeatureByName("V4_" & oldMate) Is Nothing Then
        RemoveFeature model, "V4_" & oldMate, False
    End If
    c.Transform2 = Transform(x,y,z)
    Set f = AddMate(anchor,c,16,name)
    CheckFeatures model
End Sub

Private Sub CheckMotionGroup(ByVal config As String)
    Dim c As SldWorks.Component2, p As Variant, q As Variant, spec As Variant, datum As Variant, offset As Double
    Set c=FindComponent("06_Carrier",1)
    p = c.Transform2.ArrayData
    offset = p(11)
    WriteLog "V4_MOTION " & config & " carrier_offset_mm=" & offset*1000
    spec = Array(Array("07_Block_Lower_Left",1,170),Array("08_Block_Upper_Left",1,510),Array("09_Block_Lower_Right",1,170),Array("10_Block_Upper_Right",1,510),Array("11_Nut",1,350),Array("12_Torso_Interface",1,280),Array("17_Nut_Bracket",1,350),Array("20_Fall_Arrestor",1,380),Array("20_Fall_Arrestor",2,380))
    For Each datum In spec
        Set c=FindComponent(CStr(datum(0)),CLng(datum(1)))
        q=c.Transform2.ArrayData
        WriteLog "V4_MOTION " & config & " " & c.Name2 & " relative_Z_mm=" & Format$((q(11)-offset)*1000,"0.000") & " expected_mm=" & datum(2)
        Must Abs((q(11)-offset)*1000-CDbl(datum(2))) < 0.05, "moving group offset drift " & c.Name2
    Next
End Sub

Private Sub BuildShoulder(ByVal d As SldWorks.ModelDoc2)
    Dim center As Variant, dx As Variant, dy As Variant
    If Not FindFeature(d,"V4_Shoulder_420_Centers") Is Nothing Then Exit Sub
    StartXY d
    d.SketchManager.AddToDB = True
    RectangleXY d,-282,-166,282,0
    For Each center In Array(-210#,210#)
        For Each dx In Array(-47.631397,47.631397)
            For Each dy In Array(-27.5,27.5)
                CircleXY d,CDbl(center+dx),-88+CDbl(dy),2.1
            Next
        Next
        CircleXY d,CDbl(center),-143,2.1
        For Each dx In Array(-55#,55#)
            CircleXY d,CDbl(center+dx),-78,2.5
        Next
    Next
    d.SketchManager.AddToDB = False
    ExtrudeXY d,"V4_Shoulder_420_Centers",0,22,True
    MarkText d,"V4_BaseHoleCallout","Each XS1305: 5 x M5 pilot holes, PCD 110; fifth at -Y of axis; locator pilots at x +/-55, +Y 10 mm. Final fits pending."
    MarkText d,"V4_ShoulderSplayDeg","0"
End Sub

Private Function ArmDatum(ByVal d As SldWorks.ModelDoc2) As Variant
    Dim part As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2
    Dim s As SldWorks.Surface, body As Variant, item As Variant, xy As Variant, q As Variant
    Set part=d
    For Each body In part.GetBodies2(0,False)
        Set b=body
        For Each item In b.GetFaces
            Set f=item
            Set s=f.GetSurface
            If s.IsCylinder Then
                xy=s.CylinderParams
                If Abs(xy(6)-0.063)<0.00001 And Abs(xy(4))>0.99 Then
                    q=ExactBox(b)
                    ArmDatum=Array(CDbl(xy(0)),CDbl(q(1)),CDbl(xy(2)))
                    WriteLog "XARM MOUNT DATUM mm " & xy(0)*1000 & "," & q(1)*1000 & "," & xy(2)*1000
                    Exit Function
                End If
            End If
        Next
    Next
    Must False,"no verified arm base flange cylinder along STEP Y"
End Function

Private Function ArmMountTransform(ByVal from As Variant,ByVal x As Double,ByVal y As Double,ByVal z As Double) As SldWorks.MathTransform
    Dim m(15) As Double, u As SldWorks.MathUtility, a As Variant
    Set u=sw.GetMathUtility
    m(0)=-1
    m(5)=1
    m(7)=1
    m(9)=x+from(0)
    m(10)=y-from(2)
    m(11)=z-from(1)
    m(12)=1
    a=m
    Set ArmMountTransform=u.CreateTransform(a)
End Function

Private Sub SaveNewPart(ByVal d As SldWorks.ModelDoc2,ByVal name As String,ByVal material As String)
    Dim p As SldWorks.PartDoc, e As Long,w As Long, ok As Boolean
    If Len(d.GetPathName)>0 Then Exit Sub
    Set p=d
    p.SetMaterialPropertyName2 d.ConfigurationManager.ActiveConfiguration.Name,"E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat",material
    ok=d.Extension.SaveAs(PartPath(name),0,1,Nothing,e,w)
    Must ok And e=0,"new part save " & name & " error " & e
End Sub

Private Sub MarkMass(ByVal d As SldWorks.ModelDoc2, ByVal kg As Double, ByVal source As String)
    Dim p As SldWorks.MassProperty, ok As Boolean
    MarkText d,"V4_Catalog_Mass_kg",Format$(kg,"0.000")
    MarkText d,"V4_Catalog_Mass_Source",source
    Set p=d.Extension.CreateMassProperty
    p.UseSystemUnits=True
    ok=p.SetOverrideMassValue(kg,2,Empty)
    If ok Then p.OverrideMass=True
    WriteLog d.GetTitle & " kg " & p.Mass & " override " & ok
    SaveNative d
End Sub

Private Sub MarkText(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal content As String)
    Dim n As Long
    n=d.Extension.CustomPropertyManager("").Add3(name,30,content,2)
End Sub

Private Sub CaptureAngles(ByVal tag As String)
    SetV4Iso
    WriteBMP "Isometric_" & tag
    SetCustomView Array(1#,0#,0#,0#,0#,-1#,0#,1#,0#)
    WriteBMP "Front_" & tag
    SetCustomView Array(0#,0#,1#,1#,0#,0#,0#,1#,0#)
    WriteBMP "Side_" & tag
End Sub

Private Sub SetV4Iso()
    model.Extension.SetUserPreferenceToggle 198,0,True
    SetCustomView Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626)
End Sub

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

Private Function NewPart(ByVal stem As String) As SldWorks.ModelDoc2
    Const template As String = "C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_part.prtdot"
    If Len(Dir$(PartPath(stem))) > 0 Then
        Set NewPart = OpenModel(PartPath(stem), 1, False)
    Else
        Set NewPart = sw.NewDocument(template, 0, 0, 0)
        Must Not NewPart Is Nothing, "new V3 part " & stem
    End If
End Function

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

Private Sub StartXY(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.Feature
    d.ClearSelection2 True
    Set p = Plane(d, 2)
    Must p.Select2(False, 0), "select XY"
    d.SketchManager.InsertSketch True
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

Private Sub RectangleXY(ByVal d As SldWorks.ModelDoc2, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double)
    Dim segments As Variant
    segments = d.SketchManager.CreateCornerRectangle(x0 / 1000, y0 / 1000, 0#, x1 / 1000, y1 / 1000, 0#)
    Must IsArray(segments), "rectangle sketch"
End Sub

Private Sub CircleXY(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal r As Double)
    Dim seg As SldWorks.SketchSegment
    Set seg = d.SketchManager.CreateCircleByRadius(x / 1000, y / 1000, 0#, r / 1000)
    Must Not seg Is Nothing, "circle sketch"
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


