Attribute VB_Name = "V4TestbedVerify"
Option Explicit
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"
Private Const singlePlate As String = "22_Single_Arm_Adapter"
Private Const dualPlate As String = "23_Dual_Arm_Torso_Adapter"
Private Const singleShelf As String = "26_Single_Arm_Shelf"
Private Const dualShelf As String = "27_Dual_Arm_Shelf"
Private Const armStem As String = "24_xArm7_XS1305"
Private Const toolStem As String = "25_End_Load_3p5kg"

Public Sub VerifySavedTestbed()
    On Error GoTo Failed
    Dim tag As Variant, l As SldWorks.Component2, r As SldWorks.Component2
    Dim leftConfig As String, rightConfig As String, result As Long, xyz As Variant
    Set sw=Application.SldWorks
    logId=FreeFile
    Open folder & "\verification_Modular_V4.txt" For Append As #logId
    Set model=OpenModel(folder & "\Dual_Column_Testbed_V4.SLDASM",2,False)
    Set assembly=model
    For Each tag In Array("Both_Middle","Both_Lowest","Both_Highest","Left_Low_Right_High","Left_High_Right_Low")
        GoConfig CStr(tag)
        Set l=assembly.GetComponentByName("Fixed_Column_V4-1")
        Set r=assembly.GetComponentByName("Fixed_Column_V4-2")
        Must Not l Is Nothing And Not r Is Nothing,"testbed references for " & CStr(tag)
        result=l.SetSuppression2(2)
        result=r.SetSuppression2(2)
        Select Case CStr(tag)
        Case "Both_Middle"
            leftConfig="SingleArm_Mode": rightConfig="SingleArm_Mode"
        Case "Both_Lowest"
            leftConfig="V4_Lowest": rightConfig="V4_Lowest"
        Case "Both_Highest"
            leftConfig="V4_Highest": rightConfig="V4_Highest"
        Case "Left_Low_Right_High"
            leftConfig="V4_Lowest": rightConfig="V4_Highest"
        Case "Left_High_Right_Low"
            leftConfig="V4_Highest": rightConfig="V4_Lowest"
        End Select
        l.ReferencedConfiguration=leftConfig
        r.ReferencedConfiguration=rightConfig
        model.ForceRebuild3 False
        Set l=assembly.GetComponentByName("Fixed_Column_V4-1")
        Set r=assembly.GetComponentByName("Fixed_Column_V4-2")
        Must Not l Is Nothing And Not r Is Nothing,"rebuild lost testbed instance"
        Must l.ReferencedConfiguration=leftConfig And r.ReferencedConfiguration=rightConfig,"subassembly configuration readback for " & CStr(tag) & " found " & l.ReferencedConfiguration & "/" & r.ReferencedConfiguration
        Must (l.GetSuppression=2 Or l.GetSuppression=3) And (r.GetSuppression=2 Or r.GetSuppression=3),"resolved child state"
        xyz=l.Transform2.ArrayData
        Must Abs(xyz(9)+0.4)<0.00001 And Abs(xyz(10))<0.00001 And Abs(xyz(11))<0.00001,"left column transform"
        xyz=r.Transform2.ArrayData
        Must Abs(xyz(9)-0.4)<0.00001 And Abs(xyz(10))<0.00001 And Abs(xyz(11))<0.00001,"right column transform"
        CheckFeatures model
        ReportClashes "V4 TESTBED " & CStr(tag) & " " & l.ReferencedConfiguration & "/" & r.ReferencedConfiguration
        If tag="Both_Middle" Or tag="Both_Lowest" Or tag="Both_Highest" Then
            SetV4Iso
            WriteBMP "Testbed_" & CStr(tag)
        End If
    Next
    GoConfig "Both_Middle"
    SaveNative model
    WriteLog "V4 MODULAR SAVED"
    WriteLog "V4 TESTBED CONFIGURATION REFERENCES VERIFIED"
    Close #logId
    Exit Sub
Failed:
    Dim detail As String
    detail="V4 TESTBED VERIFY ERROR " & Err.Number & " " & Err.Description
    WriteLog detail
    Close #logId
End Sub

Public Sub ContinueModes()
    On Error GoTo Failed
    Dim modes As Object, tag As Variant, parent As String, child As String
    Dim c As SldWorks.Component2, a As Variant, data(15) As Double, j As Long
    Dim u As SldWorks.MathUtility, xf As SldWorks.MathTransform
    Set sw=Application.SldWorks
    logId=FreeFile
    Open folder & "\verification_Modular_V4.txt" For Append As #logId
    WriteLog "V4 MODULAR CONTINUE CONFIGURATION " & Now
    Set model=OpenModel(folder & "\Fixed_Column_V4.SLDASM",2,False)
    Set assembly=model
    VerifyPaths
    Set modes=CreateObject("Scripting.Dictionary")
    AddExisting modes,"SinglePlate",singlePlate,1
    AddExisting modes,"DualPlate",dualPlate,1
    AddExisting modes,"SingleSeat",singleShelf,1
    AddExisting modes,"DualSeat",dualShelf,1
    AddExisting modes,"SingleArm",armStem,3
    AddExisting modes,"SingleLoad",toolStem,3
    AddExisting modes,"DualLeftArm",armStem,4
    AddExisting modes,"DualLeftLoad",toolStem,4
    AddExisting modes,"DualRightArm",armStem,5
    AddExisting modes,"DualRightLoad",toolStem,5
    For Each tag In Array("V4_Lowest","V4_Middle","V4_Highest","V4_Travel")
        parent=CStr(tag)
        SetMode parent,modes,False
        If parent="V4_Travel" Then
            Set c=FindComponent("06_Carrier",1)
            a=c.Transform2.ArrayData
            If Abs(a(11)-0.3)>0.00001 Then
                For j=0 To 15
                    data(j)=a(j)
                Next
                data(11)=0.3
                a=data
                Set u=sw.GetMathUtility
                Set xf=u.CreateTransform(a)
                WriteLog "Travel move solve=" & c.SetTransformAndSolve2(xf)
                model.ForceRebuild3 False
            End If
        End If
        AuditColumn parent
        child="DualArm_" & Mid$(parent,4)
        If parent="V4_Middle" Then child="DualArm_Mode"
        AddMode child,parent
        SetMode child,modes,True
        AuditColumn child
    Next
    AddMode "SingleArm_Mode","V4_Middle"
    SetMode "SingleArm_Mode",modes,False
    AuditColumn "SingleArm_Mode"
    GoConfig "SingleArm_Mode"
    SaveNative model
    FinishPlatform
    WriteLog "V4 MODULAR SAVED"
    Close #logId
    Exit Sub
Failed:
    Dim detail As String
    detail="V4 MODULAR CONTINUE ERROR " & Err.Number & " " & Err.Description
    If logId>0 Then
        WriteLog detail
        Close #logId
    End If
End Sub

Private Sub AddExisting(ByVal modes As Object, ByVal key As String, ByVal stem As String, ByVal instance As Long)
    Dim c As SldWorks.Component2
    Set c=FindComponent(stem,instance)
    modes.Add key,c.Name2
End Sub

Public Sub Main()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, datum As Variant, wrist As Variant
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_Modular_V4.txt" For Append As #logId
    WriteLog "V4 MODULAR " & Now & " API " & sw.RevisionNumber
    Set d = sw.GetOpenDocumentByName(folder & "\Fixed_Column_V4.SLDASM")
    If Not d Is Nothing Then sw.CloseDoc d.GetTitle
    Set d=Nothing
    stage = "machining module interfaces"
    BuildCommonInterfaces
    Set d = OpenModel(PartPath(armStem),1,True)
    datum = ArmDatum(d)
    wrist = EndPlane(d)
    sw.CloseDoc d.GetTitle
    Set d = Nothing
    stage = "single column modes"
    BuildColumn datum,wrist
    stage = "double column testbed"
    FinishPlatform
    WriteLog "V4 MODULAR SAVED"
    Close #logId
    Exit Sub
Failed:
    Dim detail As String
    detail = "V4 MODULAR ERROR " & stage & " " & Err.Number & " " & Err.Description
    If logId > 0 Then
        WriteLog detail
        Close #logId
    End If
End Sub

Private Sub BuildCommonInterfaces()
    Dim d As SldWorks.ModelDoc2, x As Variant, z As Variant
    Set d = OpenModel(PartPath("12_Torso_Interface"),1,False)
    If FindFeature(d,"V4_Quick_Change_M8_Pilots") Is Nothing Then
        StartOnFace d,1,-22
        For Each x In Array(-100#,0#,100#)
            For Each z In Array(-70#,0#,70#)
                If x <> 0 Or z <> 0 Then FaceCircle d,CDbl(x),-22,100 + CDbl(z),3.4
            Next
        Next
        CutFace d,"V4_Quick_Change_M8_Pilots",18,0
        StartOnFace d,1,-22
        FaceCircle d,-75,-22,64,4
        FaceCircle d,75,-22,136,4
        CutFace d,"V4_Quick_Change_Dowels_D8",12,0
        MarkText d,"Quick_change","8 x M8 pilot, centre omitted on 3x3 at X pitch 100 and Z pitch 70. Two D8 dowels at (-75,-36) and (75,36) relative to centre. Fits, threads and fasteners pending."
        SaveNative d
    End If
    sw.CloseDoc d.GetTitle
    BuildPlate singlePlate,220,200,False
    BuildPlate dualPlate,520,220,True
    BuildShelf singleShelf,False
    BuildShelf dualShelf,True
End Sub

Private Sub BuildPlate(ByVal stem As String, ByVal w As Double, ByVal h As Double, ByVal dual As Boolean)
    Dim d As SldWorks.ModelDoc2, x As Variant, z As Variant
    Set d = NewPart(stem)
    If FindFeature(d,"V4_Quick_Change_Plate") Is Nothing Then
        StartXY d
        d.SketchManager.AddToDB = True
        RectangleXY d,-w/2,-h/2,w/2,h/2
        For Each x In Array(-100#,0#,100#)
            For Each z In Array(-70#,0#,70#)
                If x <> 0 Or z <> 0 Then CircleXY d,CDbl(x),CDbl(z),4.5
            Next
        Next
        CircleXY d,-75,-36,4
        CircleXY d,75,36,4
        If dual Then
            CircleXY d,-20,88,2.75
            CircleXY d,20,88,2.75
        End If
        d.SketchManager.AddToDB = False
        ExtrudeXY d,"V4_Quick_Change_Plate",0,24,True
        StartOnFace d,2,24
        For Each x In Array(-100#,0#,100#)
            For Each z In Array(-70#,0#,70#)
                If x <> 0 Or z <> 0 Then FaceCircle d,CDbl(x),CDbl(z),24,8.5
            Next
        Next
        CutFace d,"V4_D17_90deg_Quick_Screw_Seats",4,45
        If dual Then MarkText d,"Head_camera","2 x D5.5 on 40 mm pitch, 88 mm above quick interface centre. Camera interface provisional."
    End If
    SaveNewPart d,stem,"7075-T6 (SN)"
    sw.CloseDoc d.GetTitle
End Sub

Private Sub BuildShelf(ByVal stem As String, ByVal dual As Boolean)
    Dim d As SldWorks.ModelDoc2, centers As Variant, cx As Variant, x As Variant, y As Variant
    Dim width As Double, j As Long, angle As Double
    Set d = NewPart(stem)
    If FindFeature(d,"V4_Arm_Horizontal_Seat") Is Nothing Then
        If dual Then
            width=564
            centers=Array(-210#,210#)
        Else
            width=180
            centers=Array(0#)
        End If
        StartXY d
        d.SketchManager.AddToDB = True
        RectangleXY d,-width/2,-166,width/2,0
        For Each cx In centers
            For Each x In Array(-47.631397,47.631397)
                For Each y In Array(-27.5,27.5)
                    CircleXY d,CDbl(cx+x),-88+CDbl(y),2.1
                Next
            Next
            CircleXY d,CDbl(cx),-143,2.1
            For Each x In Array(-55#,55#)
                CircleXY d,CDbl(cx+x),-78,2.5
            Next
        Next
        If Not dual Then
            For j=0 To 3
                angle=(45+90*j)*Atn(1)/45
                CircleXY d,65*Cos(angle),-88+65*Sin(angle),3.4
            Next
        End If
        d.SketchManager.AddToDB = False
        ExtrudeXY d,"V4_Arm_Horizontal_Seat",0,22,True
        MarkText d,"xArm","Laboratory XS1305 STEP mounting holes: 5 x M5 pilots on PCD110 with OEM phase and two D5 locating pilots."
        If Not dual Then MarkText d,"UR5","4 x M8 pilots on PCD130 per project brief. Validate exact UR5 variant, screw/dowel pattern and seating before use."
        MarkText d,"Release","Seat geometry for interference study. Structural ribs, joint fasteners, retention and load validation required."
    End If
    SaveNewPart d,stem,"7075-T6 (SN)"
    sw.CloseDoc d.GetTitle
End Sub

Private Sub BuildColumn(ByVal datum As Variant, ByVal wrist As Variant)
    Dim tag As Variant, cfg As SldWorks.Configuration, mother As SldWorks.Component2, c As SldWorks.Component2
    Dim modes As Object, names As Variant, key As Variant, f As SldWorks.Feature
    Dim config As String, parent As String, z As Double, t As SldWorks.MathTransform
    Set model = OpenModel(folder & "\Fixed_Column_V4.SLDASM",2,False)
    Set assembly = model
    VerifyPaths
    GoConfig "V4_Middle"
    WriteLog "locate mother"
    Set mother = FindComponent("12_Torso_Interface",1)
    WriteLog "located mother " & mother.Name2
    z = ComponentAxis(mother,11) + 0.1
    WriteLog "mother Z " & z
    names = Array("V4_Lowest","V4_Middle","V4_Highest","V4_Travel")
    WriteLog "initialize mode map"
    Set modes=CreateObject("Scripting.Dictionary")
    WriteLog "mode map ready"
    WriteLog "create vertical transform"
    Set t=VerticalTransform(z)
    Set c = InstallLocked(singlePlate,"Modular_Single_Backplate", mother,t)
    modes.Add "SinglePlate",c.Name2
    Set c = InstallLocked(dualPlate,"Modular_Dual_Backplate", mother,VerticalTransform(z))
    modes.Add "DualPlate",c.Name2
    Set c = InstallLocked(singleShelf,"Modular_Single_Seat",mother,Transform(0,-0.27,z-0.022))
    modes.Add "SingleSeat",c.Name2
    Set c = InstallLocked(dualShelf,"Modular_Dual_Seat",mother,Transform(0,-0.27,z-0.022))
    modes.Add "DualSeat",c.Name2
    PutArm modes,"Single",0,mother,z,datum,wrist
    PutArm modes,"DualLeft",-0.21,mother,z,datum,wrist
    PutArm modes,"DualRight",0.21,mother,z,datum,wrist
    For Each tag In names
        parent=CStr(tag)
        SetMode parent,modes,False
        AuditColumn parent
        config="DualArm_" & Mid$(parent,4)
        If parent="V4_Middle" Then config="DualArm_Mode"
        AddMode config,parent
        SetMode config,modes,True
        AuditColumn config
    Next
    AddMode "SingleArm_Mode","V4_Middle"
    SetMode "SingleArm_Mode",modes,False
    AuditColumn "SingleArm_Mode"
    GoConfig "V4_Travel"
    Set c=FindComponent("06_Carrier",1)
    Set t=Transform(0,-0.2,0.3)
    If Abs(ComponentAxis(c,11)-0.3)>0.00001 Then
        Dim a As Variant, md(15) As Double, j As Long
        a=c.Transform2.ArrayData
        For j=0 To 15
            md(j)=a(j)
        Next
        md(11)=0.3
        a=md
        Dim u As SldWorks.MathUtility
        Set u=sw.GetMathUtility
        Set t=u.CreateTransform(a)
        WriteLog "Travel move solve=" & c.SetTransformAndSolve2(t)
        model.ForceRebuild3 False
    End If
    AuditColumn "V4_Travel"
    GoConfig "SingleArm_Mode"
    SaveNative model
End Sub

Private Function VerticalTransform(ByVal z As Double) As SldWorks.MathTransform
    Dim m(15) As Double, a As Variant, u As SldWorks.MathUtility
    m(0)=1: m(5)=1: m(7)=-1: m(10)=-0.246: m(11)=z: m(12)=1
    a=m
    Set u=sw.GetMathUtility
    Set VerticalTransform=u.CreateTransform(a)
End Function

Private Function InstallLocked(ByVal stem As String, ByVal mateName As String, ByVal anchor As SldWorks.Component2, ByVal t As SldWorks.MathTransform) As SldWorks.Component2
    Dim f As SldWorks.Feature
    WriteLog "install " & mateName
    Set InstallLocked=AddPart("V4_" & stem,t)
    Set f=AddMate(anchor,InstallLocked,16,mateName)
End Function

Private Sub PutArm(ByVal modes As Object, ByVal prefix As String, ByVal x As Double, ByVal anchor As SldWorks.Component2, ByVal z As Double, ByVal datum As Variant, ByVal wrist As Variant)
    Dim c As SldWorks.Component2, mass As SldWorks.Component2, t As SldWorks.MathTransform
    Dim p As SldWorks.MathPoint, wristXYZ(2) As Double, a As Variant
    Set t=ArmMountTransform(datum,x,-0.358,z)
    Set c=InstallLocked(armStem,"Modular_Arm_" & prefix,anchor,t)
    modes.Add prefix & "Arm",c.Name2
    wristXYZ(0)=wrist(0): wristXYZ(1)=wrist(1): wristXYZ(2)=wrist(2)
    a=wristXYZ
    Dim u As SldWorks.MathUtility
    Set u=sw.GetMathUtility
    Set p=u.CreatePoint(a)
    Set p=p.MultiplyTransform(t)
    a=p.ArrayData
    Set mass=InstallLocked(toolStem,"Modular_Payload_" & prefix,c,Transform(a(0),a(1),a(2)-0.03))
    modes.Add prefix & "Load",mass.Name2
End Sub

Private Sub AddMode(ByVal config As String, ByVal parent As String)
    Dim cfg As SldWorks.Configuration
    Set cfg=model.GetConfigurationByName(config)
    If cfg Is Nothing Then Set cfg=model.ConfigurationManager.AddConfiguration2(config,"V4 modular fixture mode","",0,parent,"",True)
    Must Not cfg Is Nothing,"create configuration " & config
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
            If InStr(occurrence,"22_Shoulder_Bracket") Or InStr(occurrence,armStem) Or InStr(occurrence,toolStem) Then wanted.Add occurrence,0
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
    If config="DualArm_Mode" Or config="SingleArm_Mode" Then
        SetV4Iso
        WriteBMP "Modular_" & config
    End If
End Sub

Public Sub FinishPlatform()
    On Error GoTo Failed
    Dim l As SldWorks.Component2, r As SldWorks.Component2, c As SldWorks.Component2
    Dim p As String, tag As Variant, saveError As Long, warn As Long, ok As Boolean
    Dim kids As Variant, k As Variant
    Set sw=Application.SldWorks
    logId=FreeFile
    Open folder & "\verification_Modular_V4.txt" For Append As #logId
    stage="resolve existing testbed"
    Set model=sw.ActiveDoc
    Must Not model Is Nothing,"activate unsaved testbed"
    Must model.GetPathName="","current testbed must be the unsaved assembly"
    Set assembly=model
    kids=assembly.GetComponents(True)
    For Each k In kids
        Set c=k
        Must StrComp(c.GetPathName,folder & "\Fixed_Column_V4.SLDASM",vbTextCompare)=0,"wrong testbed reference"
        WriteLog "V4 TESTBED OCCURRENCE " & c.Name2 & " X=" & ComponentAxis(c,9)*1000
        If Right$(c.Name2,2)="-1" Then Set l=c
        If Right$(c.Name2,2)="-2" Then Set r=c
    Next
    Must Not l Is Nothing And Not r Is Nothing,"testbed needs two instances"
    stage="column placement left"
    PlaceTestColumn l,-0.4
    stage="column placement right"
    PlaceTestColumn r,0.4
    WriteLog "V4 TESTBED base centres X=-400,+400 mm; 440 mm bases; X gap 360 mm."
    p=folder & "\Dual_Column_Testbed_V4.SLDASM"
    Must Dir$(p)="","testbed exists; preserve prior saved state"
    stage="configure and inspect testbed"
    For Each tag In Array("Both_Middle","Both_Lowest","Both_Highest","Left_Low_Right_High","Left_High_Right_Low")
        If tag="Both_Middle" Then
            Dim cfg As SldWorks.Configuration
            Set cfg=model.ConfigurationManager.ActiveConfiguration
            cfg.Name=CStr(tag)
        Else
            AddMode CStr(tag),""
        End If
        GoConfig CStr(tag)
        Select Case CStr(tag)
        Case "Both_Middle"
            l.ReferencedConfiguration="SingleArm_Mode": r.ReferencedConfiguration="SingleArm_Mode"
        Case "Both_Lowest"
            l.ReferencedConfiguration="V4_Lowest": r.ReferencedConfiguration="V4_Lowest"
        Case "Both_Highest"
            l.ReferencedConfiguration="V4_Highest": r.ReferencedConfiguration="V4_Highest"
        Case "Left_Low_Right_High"
            l.ReferencedConfiguration="V4_Lowest": r.ReferencedConfiguration="V4_Highest"
        Case "Left_High_Right_Low"
            l.ReferencedConfiguration="V4_Highest": r.ReferencedConfiguration="V4_Lowest"
        End Select
        model.ForceRebuild3 False
        CheckFeatures model
        ReportClashes "V4 TESTBED " & CStr(tag) & " " & l.ReferencedConfiguration & "/" & r.ReferencedConfiguration
        If tag="Both_Middle" Or tag="Both_Lowest" Or tag="Both_Highest" Then
            SetV4Iso
            WriteBMP "Testbed_" & CStr(tag)
        End If
    Next
    GoConfig "Both_Middle"
    ok=model.Extension.SaveAs(p,0,1,Nothing,saveError,warn)
    Must ok And saveError=0,"save testbed " & saveError & " " & warn
    WriteLog "V4 MODULAR SAVED"
    Close #logId
    Exit Sub
Failed:
    WriteLog "V4 TESTBED ERROR " & stage & " " & Err.Number & " " & Err.Description
    Close #logId
End Sub

Private Function AddColumnInstance(ByVal x As Double) As SldWorks.Component2
    Dim files(0) As String, systems(0) As String, vf As Variant, vs As Variant, vt As Variant, result As Variant
    files(0)=folder & "\Fixed_Column_V4.SLDASM"
    Dim placement As SldWorks.MathTransform
    Set placement=Transform(x,0,0)
    vf=files: vs=systems: vt=placement.ArrayData
    result=assembly.AddComponents3((vf),(vt),(vs))
    Must IsArray(result),"insert column at " & x
    Set AddColumnInstance=result(LBound(result))
End Function

Private Sub PlaceTestColumn(ByVal c As SldWorks.Component2, ByVal x As Double)
    Dim data As Variant, selected As Boolean, selectName As String
    data=c.Transform2.ArrayData
    WriteLog "V4 TESTBED ACTUAL " & c.Name2 & " X/Y/Z mm=" & data(9)*1000 & "/" & data(10)*1000 & "/" & data(11)*1000
    Must Abs(data(9)-x)<0.00001 And Abs(data(10))<0.00001 And Abs(data(11))<0.00001,"verify column placement " & c.Name2
    selectName=c.GetSelectByIDString
    model.ClearSelection2 True
    selected=model.Extension.SelectByID2(selectName,"COMPONENT",0,0,0,False,0,Nothing,0)
    WriteLog "V4 TESTBED SELECT " & c.Name2 & " status=" & selected
    Must selected,"select column to fix " & selectName
    assembly.FixComponent
    model.ClearSelection2 True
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

Private Sub SaveNewPart(ByVal d As SldWorks.ModelDoc2,ByVal name As String,ByVal material As String)
    Dim p As SldWorks.PartDoc, e As Long,w As Long, ok As Boolean
    If Len(d.GetPathName)>0 Then Exit Sub
    Set p=d
    p.SetMaterialPropertyName2 d.ConfigurationManager.ActiveConfiguration.Name,"E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat",material
    ok=d.Extension.SaveAs(PartPath(name),0,1,Nothing,e,w)
    Must ok And e=0,"new part save " & name & " error " & e
End Sub

Private Sub MarkText(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal content As String)
    Dim n As Long
    n=d.Extension.CustomPropertyManager("").Add3(name,30,content,2)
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
    Open folder & "\verification_Modular_V4.txt" For Append As #logId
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

Private Sub StartOnFace(ByVal d As SldWorks.ModelDoc2, ByVal axis As Long, ByVal coordinate As Double)
    Dim p As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2, best As SldWorks.Face2
    Dim shape As Variant, item As Variant, q As Variant, bestArea As Double, area As Double
    Dim sketch As SldWorks.Sketch
    Set p = d
    Set sketch = d.GetActiveSketch2
    If Not sketch Is Nothing Then d.SketchManager.InsertSketch True
    d.ClearSelection2 True
    For Each shape In p.GetBodies2(0,False)
        Set b = shape
        For Each item In b.GetFaces
            Set f = item
            If f.GetSurface.IsPlane Then
                q = f.GetBox
                If Abs(q(axis) * 1000 - coordinate) < 0.01 And Abs(q(axis+3) * 1000 - coordinate) < 0.01 Then
                    area = f.GetArea
                    If area > bestArea Then
                        Set best = f
                        bestArea = area
                    End If
                End If
            End If
        Next
    Next
    Must Not best Is Nothing, "datum plane absent: axis " & axis & " coord " & coordinate
    Must best.Select4(False, Nothing), "select exterior drilling datum"
    d.SketchManager.InsertSketch True
    d.SketchManager.AddToDB = True
End Sub

Private Sub FaceCircle(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal z As Double, ByVal r As Double)
    Dim u As SldWorks.MathUtility, p As SldWorks.MathPoint, a As Variant, sk As SldWorks.Sketch, t As SldWorks.SketchSegment
    Set u = sw.GetMathUtility
    Dim origin(2) As Double
    origin(0)=x/1000: origin(1)=y/1000: origin(2)=z/1000
    a=origin
    Set p = u.CreatePoint(a)
    Set sk = d.GetActiveSketch2
    Set p = p.MultiplyTransform(sk.ModelToSketchTransform)
    a = p.ArrayData
    Must Abs(a(2)) < 0.00001, "typed hole point and sketch plane mismatch at " & x & "," & y & "," & z & ", local z=" & a(2) * 1000
    Set t = d.SketchManager.CreateCircleByRadius(a(0),a(1),0,r/1000)
    Must Not t Is Nothing, "create hole at " & x & "," & y & "," & z
End Sub

Private Sub CutFace(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal depth As Double, ByVal taper As Double)
    Dim ft As SldWorks.Feature, k As Long, rev As Variant, dep As Double, rad As Double
    d.SketchManager.AddToDB = False
    If depth = 0 Then k = 1
    dep = depth / 1000
    If dep = 0 Then dep = 0.01
    rad = taper * 3.14159265358979 / 180
    For Each rev In Array(False, True)
        d.ClearSelection2 True
        Set ft = d.FeatureManager.FeatureCut4(True,False,CBool(rev),k,0,dep,dep,taper<>0,False,False,False,rad,0#,False,False,False,False,False,True,True,False,False,False,0,0#,False,False)
        If Not ft Is Nothing Then Exit For
    Next
    Must Not ft Is Nothing, "solid hole feature " & name
    ft.Name = name
    CheckFeatures d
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