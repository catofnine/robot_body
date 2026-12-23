Attribute VB_Name = "V4EndAudit"
Option Explicit
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"

Public Sub Finish()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, c As SldWorks.Component2, arm As SldWorks.Component2, fixedGusset As SldWorks.Component2, f As SldWorks.Feature
    Dim u As SldWorks.MathUtility, pt As SldWorks.MathPoint, a As Variant, p As Variant, tag As Variant
    Dim armLocal(2) As Double, pointData As Variant, j As Long, phase As String, lower As Variant, brake As Variant, joint As Variant
    Dim p1 As Variant, p2 As Variant, distance As Double, gap As Double, minGap As Double, limit As SldWorks.DistanceMateFeatureData
    Set sw=Application.SldWorks
    Set u=sw.GetMathUtility
    logId=FreeFile
    Open folder & "\verification_V4.txt" For Append As #logId
    phase="find xArm7 end-flange plane"
    Set d=OpenModel(PartPath("24_xArm7_XS1305"),1,False)
    a=EndPlane(d)
    SetArmMass d
    phase="audit all native parts"
    AuditPartFiles

    phase="attach 3.5kg load placeholders"
    Set model=OpenModel(folder & "\Fixed_Column_V4.SLDASM",2,False)
    Set assembly=model
    GoConfig "V4_Middle"
    For j=1 To 2
        Set arm=FindComponent("24_xArm7_XS1305",j)
        If LocateComponent("25_End_Load_3p5kg",j) Is Nothing Then
            armLocal(0)=CDbl(a(0)): armLocal(1)=CDbl(a(1)): armLocal(2)=CDbl(a(2))
            pointData=armLocal
            Set pt=u.CreatePoint(pointData)
            Set pt=pt.MultiplyTransform(arm.Transform2)
            p=pt.ArrayData
            Set c=AddPart("V4_25_End_Load_3p5kg",Transform(p(0),p(1),p(2)-0.03))
            Set f=AddMate(arm,c,16,"V4_ArmTool_3p5kg_" & j)
        End If
    Next
    phase="rebuild, clearances and final views"
    minGap=100000#
    For Each tag In Array("Lowest","Middle","Highest","Travel")
        GoConfig "V4_" & CStr(tag)
        VerifyPaths
        CheckFeatures model
        ReportClashes "V4_DELIVERY " & CStr(tag)
        For j=1 To 2
            Set c=FindComponent("16_Front_Gusset",j)
            Set fixedGusset=c
            lower=c.GetBox(False,False)
            Set c=FindComponent("20_Fall_Arrestor",j)
            brake=c.GetBox(False,False)
            distance = model.ClosestDistance(fixedGusset, c, p1, p2)
            WriteLog "V4_BRAKE_GUSSET_3D " & CStr(tag) & " pair=" & j & " mm=" & Format$(distance*1000,"0.000")
            gap=(brake(2)-lower(5))*1000
            If gap<minGap Then minGap=gap
        Next
        If tag="Lowest" Or tag="Highest" Then CaptureAngles CStr(tag)
    Next
    WriteLog "V4 BREMS swept Z separation lower bound mm=" & Format$(minGap,"0.000") & " for the modeled bodies, excluding hose/fittings"
    Set f=assembly.FeatureByName("Travel_Limit_0_to_600_mm")
    Must Not f Is Nothing,"V4 canonical travel mate"
    Set limit=f.GetDefinition
    Must Abs(limit.MinimumDistance)<0.000001 And Abs(limit.MaximumDistance-0.6)<0.000001,"V4 travel mate bounds"
    WriteLog "V4 DELIVERY LIMIT min_mm=" & limit.MinimumDistance*1000 & " max_mm=" & limit.MaximumDistance*1000 & " suppressed=" & f.IsSuppressed
    Call PayloadBudget
    GoConfig "V4_Travel"
    SetV4Iso
    SaveNative model
    WriteLog "V4 END LOAD STARTING POSE SAVED"
    Close #logId
    Exit Sub
Failed:
    Dim msg As String
    msg="V4 ENDLOAD ERROR phase=" & phase & " " & Err.Number & " " & Err.Description
    If logId>0 Then
        WriteLog msg
        Close #logId
    End If
End Sub

Private Function EndPlane(ByVal d As SldWorks.ModelDoc2) As Variant
    Dim hd As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2
    Dim raw As Variant, item As Variant, q As Variant, bbox As Variant, best As Double, surface As Double
    Set hd=d
    For Each raw In hd.GetBodies2(0,False)
        Set b=raw
        If InStr(1,b.Name,"P08",vbTextCompare)>0 Then
            bbox=ExactBox(b)
            For Each item In b.GetFaces
                Set f=item
                If f.GetSurface.IsPlane Then
                    q=f.GetBox
                    If Abs(q(1)-q(4))<0.00001 And Abs(q(1)-bbox(1))<0.0002 Then
                        surface=f.GetArea
                        If surface>best Then
                            best=surface
                            EndPlane=Array((q(0)+q(3))/2#,q(1),(q(2)+q(5))/2#)
                        End If
                    End If
                End If
            Next
        End If
    Next
    Must best>0.0001,"could not verify area of imported xArm7 end-plane"
    q=EndPlane
    WriteLog "V4_TOOL_END_PLANE mm xyz=" & q(0)*1000 & "," & q(1)*1000 & "," & q(2)*1000 & " area_mm2=" & best*1000000
End Function

Private Sub PayloadBudget()
    Dim c As SldWorks.Component2, d As SldWorks.ModelDoc2, m As SldWorks.MassProperty
    Dim item As Variant, group As Variant, values As Double, add As Double, bytes As Variant
    group=Array(Array("06_Carrier",1,0#),Array("12_Torso_Interface",1,0#),Array("17_Nut_Bracket",1,0#),Array("22_Shoulder_Bracket",1,0#),Array("11_Nut",1,1.11),Array("07_Block_Lower_Left",1,0.51),Array("08_Block_Upper_Left",1,0.51),Array("09_Block_Lower_Right",1,0.51),Array("10_Block_Upper_Right",1,0.51),Array("20_Fall_Arrestor",2,0.64),Array("24_xArm7_XS1305",2,14.3),Array("25_End_Load_3p5kg",2,3.5))
    For Each item In group
        Set c=FindComponent(CStr(item(0)),1)
        Set d=c.GetModelDoc2
        Set m=d.Extension.CreateMassProperty
        m.UseSystemUnits=True
        add=CDbl(item(2))
        If add=0# Then add=m.Mass
        WriteLog "V4_MOVING_MASS " & item(0) & " each_kg=" & Format$(add,"0.000000") & " count=" & item(1)
        values=values+add*CLng(item(1))
    Next
    WriteLog "V4_MOVING_TOTAL kg=" & Format$(values,"0.000000") & " based on measured custom parts, specified catalog items and end-load equivalent."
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

Private Sub SetArmMass(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.MassProperty, result As Long
    Set p=d.Extension.CreateMassProperty
    p.UseSystemUnits=True
    Must p.SetOverrideMassValue(14.3,2,Empty),"xArm7 product mass override"
    p.OverrideMass=True
    result=d.Extension.CustomPropertyManager("").Add3("V4_Catalog_Mass_kg",30,"14.3",2)
    result=d.Extension.CustomPropertyManager("").Add3("V4_Catalog_Mass_Source",30,"UFACTORY xArm Hardware Manual 1305, xArm7 body only.",2)
    CheckFeatures d
    SaveNative d
End Sub

Private Sub AuditPartFiles()
    Dim s As String, files As Collection, name As Variant, part As SldWorks.PartDoc, d As SldWorks.ModelDoc2
    Dim p As SldWorks.MassProperty, b As SldWorks.Body2, f As SldWorks.Face2, sf As SldWorks.Surface
    Dim entity As Variant, item As Variant, q As Variant, cones As Long, r As String, counts As Object
    Dim volume As Double, bounds As Variant, x As Long, lo(2) As Double, hi(2) As Double, metric As Variant, label As String
    Set files=New Collection
    s=Dir$(folder & "\Parts\V4_*.SLDPRT")
    Do While Len(s)>0
        files.Add s
        s=Dir$()
    Loop
    For Each name In files
        Set d=OpenModel(folder & "\Parts\" & CStr(name),1,False)
        Set part=d
        CheckFeatures d
        Set p=d.Extension.CreateMassProperty
        p.UseSystemUnits=True
        Set counts=CreateObject("Scripting.Dictionary")
        For x=0 To 2
            lo(x)=1E+9: hi(x)=-1E+9
        Next
        volume=0#
        cones=0
        For Each item In part.GetBodies2(0,False)
            Set b=item
            bounds=ExactBox(b)
            q=b.GetMassProperties(1#)
            volume=volume+q(3)
            For x=0 To 2
                If bounds(x)<lo(x) Then lo(x)=bounds(x)
                If bounds(x+3)>hi(x) Then hi(x)=bounds(x+3)
            Next
            For Each entity In b.GetFaces
                Set f=entity
                Set sf=f.GetSurface
                If sf.IsCylinder Then
                    q=sf.CylinderParams
                    r=Format$(q(6)*1000,"0.000")
                    If Not counts.Exists(r) Then counts(r)=0
                    counts(r)=counts(r)+1
                ElseIf sf.IsCone Then
                    cones=cones+1
                End If
            Next
        Next
        label=""
        For Each metric In counts.Keys
            label=label & " R" & metric & "=" & counts(metric)
        Next
        WriteLog "V4_NATIVE_PART " & CStr(name) & " API_mass_kg=" & Format$(p.Mass,"0.000000") & " volume_mm3=" & Format$(volume*1000000000#,"0.000") & " box_mm=" & Format$((hi(0)-lo(0))*1000,"0.000") & "x" & Format$((hi(1)-lo(1))*1000,"0.000") & "x" & Format$((hi(2)-lo(2))*1000,"0.000") & " cylinders" & label & " cones=" & cones
    Next
End Sub
