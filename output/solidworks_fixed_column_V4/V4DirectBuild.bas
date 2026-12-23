Attribute VB_Name = "V4DirectBuild"
Option Explicit
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"
Private Const draft As String = "E:\research\robot_body\models\V4_direct_draft\"
Private Const armStem As String = "24_xArm7_XS1305"
Private Const toolStem As String = "25_End_Load_3p5kg"

Public Sub AssembleDirectModes()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, c As SldWorks.Component2, mother As SldWorks.Component2
    Dim m As Object, arm As SldWorks.ModelDoc2, datum As Variant, wrist As Variant
    Dim entry As Variant, spec As Variant, cfg As SldWorks.Configuration
    Dim name As Variant, shift As Double, x As Double, y As Double, z As Double
    Dim xf As SldWorks.MathTransform
    Set sw=Application.SldWorks
    logId=FreeFile
    Open folder & "\verification_V4_DirectDraft.txt" For Append As #logId
    stage="verify direct interface saved"
    Set d=OpenModel(PartPath("12_Torso_Interface"),1,True)
    Must Not FindFeature(d,"V4_Direct_320x24x240_Plate") Is Nothing,"run and verify V4DirectInterface.BuildInterface first"
    sw.CloseDoc d.GetTitle
    stage="import the checked demonstrator STEP parts"
    spec=Array(Array("22_Torso_Shell","V4_22_Demo_Chest_Panel"), _
        Array("28_Torso_Tray_Backplate","V4_Demo_Dual_Torso_Tray_Backplate"), _
        Array("29_Torso_Shoulder_Shelf","V4_Demo_Dual_Torso_Shoulder_Shelf"), _
        Array("30_Torso_Shelf_Stiffener_Left","V4_Demo_Dual_Torso_Shelf_Stiffener_1"), _
        Array("31_Torso_Shelf_Stiffener_Right","V4_Demo_Dual_Torso_Shelf_Stiffener_2"))
    For Each entry In spec
        ImportPart CStr(entry(0)),CStr(entry(1))
    Next
    stage="retrieve XS1305 flange datums"
    Set arm=OpenModel(PartPath(armStem),1,True)
    datum=ArmDatum(arm)
    wrist=EndPlane(arm)
    sw.CloseDoc arm.GetTitle
    stage="install new arms, load models and shell frame"
    Set model=OpenModel(folder & "\Fixed_Column_V4.SLDASM",2,False)
    Set assembly=model
    VerifyPaths
    GoConfig "V4_Middle"
    Set mother=FindComponent("12_Torso_Interface",1)
    Set c=FindComponent("06_Carrier",1)
    shift=ComponentAxis(c,11)
    Must Abs(shift-0.3)<0.00001,"expected V4 middle placement before installing locks"
    Set m=CreateObject("Scripting.Dictionary")
    Set xf=WallTransform(datum,0,-0.246,0.38+shift)
    PutArm m,"Single",mother,xf,wrist,True
    For Each entry In spec
        Set xf=Transform(0,0,shift)
        Set c=InstallLocked(CStr(entry(0)),"Direct_Dual_" & CStr(entry(0)),mother,xf)
        m.Add "DualBody_" & CStr(entry(0)),c.Name2
    Next
    Set xf=ArmMountTransform(datum,-0.21,-0.367,0.442+shift)
    PutArm m,"DualLeft",mother,xf,wrist,False
    Set xf=ArmMountTransform(datum,0.21,-0.367,0.442+shift)
    PutArm m,"DualRight",mother,xf,wrist,False
    Set cfg=model.GetConfigurationByName("DualArm_Mode")
    If Not cfg Is Nothing Then cfg.Name="DualArm_Torso_Mode"
    stage="verify all direct and torso configurations"
    For Each name In Array("V4_Lowest","V4_Middle","V4_Highest","V4_Travel","SingleArm_Mode", _
        "DualArm_Lowest","DualArm_Torso_Mode","DualArm_Highest","DualArm_Travel")
        SetMode CStr(name),m,Left$(CStr(name),4)="Dual"
        AuditColumn CStr(name)
    Next
    GoConfig "SingleArm_Mode"
    SaveNative model
    WriteLog "V4 DIRECT MODES SAVED"
    Close #logId
    Exit Sub
Failed:
    Dim message As String
    message="V4 DIRECT BUILD ERROR " & stage & " " & Err.Number & " " & Err.Description
    If logId>0 Then
        WriteLog message
        Close #logId
    End If
End Sub

Private Sub ImportPart(ByVal stem As String, ByVal stepStem As String)
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, options As Object, p As SldWorks.PartDoc
    Dim previous As Boolean, changed As Boolean, e As Long, w As Long
    Dim kind As String, title As String
    If Len(Dir$(PartPath(stem)))>0 Then Exit Sub
    previous=sw.GetUserPreferenceToggle(691)
    changed=True
    sw.SetUserPreferenceToggle 691,False
    Set options=sw.GetImportFileData(draft & stepStem & ".step")
    Set d=sw.LoadFile4(draft & stepStem & ".step","r",options,e)
    sw.SetUserPreferenceToggle 691,previous
    changed=False
    Must Not d Is Nothing,"error importing " & stepStem & " " & e
    Must d.GetType=1,"STEP import requires a part " & stepStem
    Set p=d
    If stem<>"22_Torso_Shell" Then
        p.SetMaterialPropertyName2 d.ConfigurationManager.ActiveConfiguration.Name, _
            "E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat","7075-T6 (SN)"
    End If
    CheckFeatures d
    Must d.Extension.SaveAs(PartPath(stem),0,1,Nothing,e,w),"save imported demo component " & stem
    Must e=0,"save imported demo component code " & e
    sw.CloseDoc d.GetTitle
    Exit Sub
Failed:
    Dim errorNumber As Long, description As String
    errorNumber=Err.Number
    description=Err.Description
    If changed Then sw.SetUserPreferenceToggle 691,previous
    Err.Raise errorNumber,,description
End Sub

Private Function WallTransform(ByVal datum As Variant, ByVal x As Double, ByVal y As Double, ByVal z As Double) As SldWorks.MathTransform
    Dim matrix(15) As Double, value As Variant, u As SldWorks.MathUtility
    matrix(0)=1: matrix(4)=-1: matrix(8)=-1: matrix(12)=1
    matrix(9)=x-datum(0): matrix(10)=y+datum(1): matrix(11)=z+datum(2)
    value=matrix
    Set u=sw.GetMathUtility
    Set WallTransform=u.CreateTransform(value)
End Function

Private Function ToolWallTransform(ByVal x As Double, ByVal y As Double, ByVal z As Double) As SldWorks.MathTransform
    Dim matrix(15) As Double, value As Variant, u As SldWorks.MathUtility
    matrix(0)=1: matrix(5)=-1: matrix(7)=1: matrix(12)=1
    matrix(9)=x: matrix(10)=y: matrix(11)=z
    value=matrix
    Set u=sw.GetMathUtility
    Set ToolWallTransform=u.CreateTransform(value)
End Function


Private Function InstallLocked(ByVal stem As String, ByVal mateName As String, ByVal anchor As SldWorks.Component2, ByVal t As SldWorks.MathTransform) As SldWorks.Component2
    Dim f As SldWorks.Feature
    WriteLog "install " & mateName
    Set InstallLocked=AddPart("V4_" & stem,t)
    Set f=AddMate(anchor,InstallLocked,16,mateName)
End Function

Private Sub PutArm(ByVal modes As Object, ByVal prefix As String, ByVal anchor As SldWorks.Component2, ByVal t As SldWorks.MathTransform, ByVal wrist As Variant, ByVal wall As Boolean)
    Dim c As SldWorks.Component2, mass As SldWorks.Component2
    Dim p As SldWorks.MathPoint, wristXYZ(2) As Double, a As Variant
    Set c=InstallLocked(armStem,"Direct_Arm_" & prefix,anchor,t)
    modes.Add prefix & "Arm",c.Name2
    wristXYZ(0)=wrist(0): wristXYZ(1)=wrist(1): wristXYZ(2)=wrist(2)
    a=wristXYZ
    Dim u As SldWorks.MathUtility
    Set u=sw.GetMathUtility
    Set p=u.CreatePoint(a)
    Set p=p.MultiplyTransform(t)
    a=p.ArrayData
    Dim toolXf As SldWorks.MathTransform
    If wall Then
        Set toolXf=ToolWallTransform(a(0),a(1),a(2))
    Else
        Set toolXf=Transform(a(0),a(1),a(2)-0.03)
    End If
    Set mass=InstallLocked(toolStem,"Direct_Payload_" & prefix,c,toolXf)
    modes.Add prefix & "Load",mass.Name2
End Sub

Private Sub SetMode(ByVal config As String, ByVal modes As Object, ByVal dual As Boolean)
    Dim key As Variant, k As Variant, state As Long, result As Long
    Dim c As SldWorks.Component2, kids As Variant, id As Object, wanted As Object
    Dim occurrence As String, isDualPart As Boolean
    GoConfig config
    Set id=CreateObject("Scripting.Dictionary")
    Set wanted=CreateObject("Scripting.Dictionary")
    For Each key In modes.Keys
        occurrence=CStr(modes(key))
        id.Add occurrence,True
        isDualPart=Left$(CStr(key),4)="Dual"
        state=2
        If isDualPart Xor dual Then state=0
        wanted.Add occurrence,state
    Next
    kids=assembly.GetComponents(True)
    For Each k In kids
        Set c=k
        occurrence=c.Name2
        If Not id.Exists(occurrence) Then
            If InStr(occurrence,"22_Shoulder_Bracket") Or InStr(occurrence,armStem) Or InStr(occurrence,toolStem) Or InStr(occurrence,"22_Single_Arm_Adapter") Or InStr(occurrence,"23_Dual_Arm_Torso_Adapter") Or InStr(occurrence,"26_Single_Arm_Shelf") Or InStr(occurrence,"27_Dual_Arm_Shelf") Then wanted.Add occurrence,0
        End If
    Next
    For Each key In wanted.Keys
        occurrence=CStr(key)
        Set c=assembly.GetComponentByName(occurrence)
        Must Not c Is Nothing,"missing occurrence " & occurrence
        state=CLng(wanted(occurrence))
        result=c.SetSuppression2(state)
        WriteLog "V4 MODE SET " & config & " " & occurrence & " target=" & state & " result=" & result
    Next
    model.ForceRebuild3 False
    For Each key In wanted.Keys
        occurrence=CStr(key)
        Set c=assembly.GetComponentByName(occurrence)
        state=CLng(wanted(occurrence))
        result=c.GetSuppression
        WriteLog "V4 MODE READBACK " & config & " " & occurrence & " target=" & state & " actual=" & result
        If state=0 Then
            Must result=0,"configuration should suppress " & occurrence
        Else
            Must result=2 Or result=3,"configuration should resolve " & occurrence
        End If
    Next
End Sub

Private Sub AuditColumn(ByVal config As String)
    Dim c As SldWorks.Component2, f As SldWorks.Feature, limits As Object
    GoConfig config
    VerifyPaths
    CheckFeatures model
    Set c=FindComponent("06_Carrier",1)
    Set f=assembly.FeatureByName("Travel_Limit_0_to_600_mm")
    Must Not f Is Nothing,"missing travel limit mate"
    Set limits=f.GetDefinition
    WriteLog "V4 MODULAR CONFIG " & config & " slide_mm=" & Format$(ComponentAxis(c,11)*1000,"0.000") & " limit_mm=" & limits.MinimumDistance*1000 & "/" & limits.MaximumDistance*1000
    ReportClashes "V4 MODULAR " & config
    If config="DualArm_Torso_Mode" Or config="SingleArm_Mode" Then
        SetV4Iso
        WriteBMP "Direct_" & config
    End If
End Sub

Private Function ComponentAxis(ByVal c As SldWorks.Component2, ByVal i As Long) As Double
    Dim a As Variant
    a=c.Transform2.ArrayData
    ComponentAxis=a(i)
End Function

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
    If model.GetType = 2 Then assembly.EditAssembly
    If assembly.GetLightWeightComponentCount > 0 Then assembly.ResolveAllLightWeightComponents False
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
    Open folder & "\verification_V4_DirectDraft.txt" For Append As #logId
End Sub

Private Sub SaveNative(ByVal d As SldWorks.ModelDoc2)
    Dim e As Long, w As Long, ok As Boolean
    Must Left$(LCase$(d.GetPathName), Len(folder) + 1) = LCase$(folder & "\"), "refuse writing outside V4"
    ok = d.Save3(1, e, w)
    WriteLog "save native " & d.GetPathName & " status=" & ok & " error=" & e & " warning=" & w
    Must ok And e = 0, "native save error"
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
    Dim count As Long
    count=mgr.GetInterferenceCount
    mgr.Done
    Must count=0, "stop on any assembly interference in " & label
End Sub

Private Sub SetV4Iso()
    model.Extension.SetUserPreferenceToggle 198,0,True
    SetCustomView Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626)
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