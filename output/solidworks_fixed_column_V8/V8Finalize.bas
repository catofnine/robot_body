Attribute VB_Name = "V8Finalize"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8\"
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc
Private stage As String
Private trackNames(2) As String
Private limitNames(2) As String
Private checkPose As Object

Public Sub Main()
    On Error GoTo Failed
    Dim rows As Collection,r As Variant,c As SldWorks.Component2
    Dim e As Long,w As Long,oldPart As String,oldMode As Boolean,restore As Boolean
    Dim name As Variant,i As Long,loaded As SldWorks.ModelDoc2
    Set sw=Application.SldWorks
    stage="end relief part import"
    oldPart=sw.GetUserPreferenceStringValue(8)
    oldMode=sw.GetUserPreferenceToggle(111)
    restore=True
    sw.SetUserPreferenceToggle 111,True
    sw.SetUserPreferenceStringValue 8,"C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_part.prtdot"
    Set rows=ReadRows("New_Parts.tsv")
    For Each r In rows
        If r(0)="V8_13_Unified_Flange_RevA" Then ImportPart r
    Next
    sw.SetUserPreferenceToggle 111,oldMode
    sw.SetUserPreferenceStringValue 8,oldPart
    restore=False
    stage="replace shop flange"
    Set doc=sw.OpenDoc6(root & "Dual_Column_BackToBack_V8.SLDASM",2,1,"",e,w)
    Ensure Not doc Is Nothing,"cannot open saved V8"
    Set loaded=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    If Not loaded Is Nothing Then Set doc=loaded
    Set assy=doc
    GoToConfig "V8_Arms_Middle_Panel_Mid"
    assy.EditAssembly
    Set c=assy.GetComponentByName("V8_13_Unified_Flange-1")
    Ensure Not c Is Nothing,"old flange occurrence missing"
    doc.ClearSelection2 True
    Ensure doc.Extension.SelectByID2(c.GetSelectByIDString,"COMPONENT",0,0,0,False,0,Nothing,0),"select old V8 flange"
    Ensure assy.ReplaceComponents(root & "Parts\V8_13_Unified_Flange_RevA.SLDPRT","",True,False),"replace V8 flange"
    Set c=assy.GetComponentByName("V8_13_Unified_Flange_RevA-1")
    Ensure Not c Is Nothing,"new V8 flange occurrence missing"
    FixNativeComponent c
    Ensure doc.Save3(1,e,w),"save revised flange"
    Note "REVISED FLANGE SAVED e=" & e & " w=" & w
    stage="verify final configuration set"
    i=0
    For Each name In Array("V8_Arms_Lowest_Panel_Mid","V8_Arms_Middle_Panel_Mid","V8_Arms_Highest_Panel_Top","V8_Interactive_Travel")
        GoToConfig CStr(name)
        Ensure doc.ForceRebuild3(False),"configuration rebuild " & name
        RecordAssembly CStr(name),i
        NativeInterference CStr(name)
        i=i+1
    Next
    GoToConfig "V8_Arms_Middle_Panel_Mid"
    Ensure doc.Save3(1,e,w),"save final V8 assembly"
    Note "REVISED FINAL SAVE e=" & e & " w=" & w
    Exit Sub
Failed:
    Note "FINALIZE ERROR " & stage & " " & Err.Number & " " & Err.Description
    If restore Then
        sw.SetUserPreferenceToggle 111,oldMode
        sw.SetUserPreferenceStringValue 8,oldPart
    End If
End Sub

Private Sub RecordAssembly(ByVal nm As String,ByVal idx As Long)
    Dim components As Variant,item As Variant,c As SldWorks.Component2
    Dim stem As String,p As String,t As SldWorks.MathTransform,a As Variant
    Dim count As Long,z As Double,sz As Double,carriers As Long
    z=0.3
    If idx=0 Then z=0
    If idx=2 Then z=0.6
    sz=0.9
    If idx=2 Then sz=1.15
    components=assy.GetComponents(True)
    For Each item In components
        Set c=item
        p=c.GetPathName
        Ensure InStr(1,p,root & "Parts\",vbTextCompare)=1,"external component " & p
        stem=c.Name2
        If InStr(stem,"V8_06_Carrier-")=1 Or InStr(stem,"V8_29_Panel_Carriage-")=1 Then
            Set t=c.Transform2
            a=t.ArrayData
            Ensure Abs(a(11)-IIf(InStr(stem,"V8_06_")=1,z,sz))<0.00001,"position mismatch " & stem
            Note "REVISED POSITION " & nm & " " & stem & " z_mm=" & a(11)*1000
            carriers=carriers+1
        End If
        count=count+1
    Next
    Ensure carriers=3,"missing moving assembly groups"
    Note "REVISED REFERENCES " & nm & " count=" & count & " all V8"
End Sub
Private Function ReadRows(ByVal stem As String) As Collection
    Dim f As Integer,s As String,r As Variant
    Set ReadRows=New Collection
    f=FreeFile
    Open root & "Audit\" & stem For Input As #f
    Do While Not EOF(f)
        Line Input #f,s
        r=Split(s,vbTab)
        Ensure UBound(r)=6 And Left$(r(0),3)="V8_","invalid input row"
        ReadRows.Add r
    Loop
    Close #f
End Function

Private Sub BuildV8(ByVal pending As Collection,ByVal reused As Collection)
    Dim base As SldWorks.Component2,c As SldWorks.Component2,anchor As SldWorks.Component2,m As SldWorks.Feature
    Dim ref(2) As SldWorks.Component2, moving(2) As SldWorks.Component2,pi(2) As String
    Dim side As Long,i As Long,j As Long,role As Long,r As Variant,names As Variant,e As Long,w As Long
    Dim cfg As SldWorks.Configuration,t As SldWorks.MathTransform,tag As String,lockPin As String
    Set checkPose=CreateObject("Scripting.Dictionary")
    Ensure Len(Dir$(root & "Dual_Column_BackToBack_V8.SLDASM"))=0,"V8 output exists"
    NewAssembly
    For Each r In pending
        If LCase$(r(5))="false" Then
            Set c=InsertAt(CStr(r(0)),Matrix(0,0,0))
            FixNativeComponent c
            If r(0)="V8_01_Unified_Base" Then Set base=c
        End If
    Next
    For i=0 To 1
        side=2*i-1
        tag=IIf(i=0,"L","R")
        For Each r In reused
            If r(5)="Fixed" Or r(5)=tag Then
                Set c=InsertAt(CStr(r(0)),SidePose(side,0,False))
                FixNativeComponent c
                If r(0)="V8_02_Column_" & tag Then Set ref(i)=c
            End If
        Next
        Set moving(i)=InsertAt("V8_06_Carrier",SidePose(side,0.3,False))
        trackNames(i)=moving(i).Name2
        For Each r In reused
            If (r(5)="Moving" Or r(5)="SingleArm") And r(0)<>"V8_06_Carrier" Then
                role=1
                If r(5)="SingleArm" Then role=2
                Set c=InsertAt(CStr(r(0)),SidePose(side,0.3,role=2))
                Set m=Mate(moving(i),c,16,"V8_Rigid_" & tag & "_" & r(0),0,False)
                checkPose.Add c.Name2,Array(i,role)
            End If
        Next
    Next
    Set ref(2)=base
    Set moving(2)=InsertAt("V8_29_Panel_Carriage",Matrix(0,0,0.9))
    trackNames(2)=moving(2).Name2
    Set c=InsertAt("V8_30_Control_Panel",Matrix(0,0,0.9))
    Set m=Mate(moving(2),c,16,"V8_Rigid_Screen",0,False)
    checkPose.Add c.Name2,Array(2,3)
    Set c=InsertAt("V8_31_Panel_Lock_Pin",Matrix(0,0,0.9))
    lockPin=c.Name2
    Set m=Mate(moving(2),c,16,"V8_Rigid_Pin",0,False)
    checkPose.Add c.Name2,Array(2,3)
    For i=0 To 2
        pi(i)=ref(i).Name2
        Set m=Mate(Plane(ref(i),0),Plane(moving(i),0),0,"V8_Guide0_" & i,0,False)
        Set m=Mate(Plane(ref(i),1),Plane(moving(i),1),0,"V8_Guide1_" & i,0,False)
        limitNames(i)="V8_Travel_Limit_" & i
        If i=2 Then
            Set m=Mate(Plane(ref(i),2),Plane(moving(i),2),5,limitNames(i),0.9,True,0.65,1.15)
        Else
            Set m=Mate(Plane(ref(i),2),Plane(moving(i),2),5,limitNames(i),0.3,True,0,0.6)
        End If
    Next
    names=Array("V8_Arms_Lowest_Panel_Mid","V8_Arms_Middle_Panel_Mid","V8_Arms_Highest_Panel_Top","V8_Interactive_Travel")
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    cfg.Name=CStr(names(3))
    For i=0 To 2
        Set cfg=doc.ConfigurationManager.AddConfiguration2(CStr(names(i)),"V7 stationary verification","",0,"","",True)
        Ensure Not cfg Is Nothing,"configuration creation"
    Next
    For j=0 To 2
        GoToConfig CStr(names(j))
        For i=0 To 2
            Set m=assy.FeatureByName(limitNames(i))
            Ensure m.SetSuppression2(0,1,Empty),"suppress limit in indexed height configuration"
            Set anchor=assy.GetComponentByName(pi(i))
            Set c=assy.GetComponentByName(trackNames(i))
            Set m=MakeHeight(anchor,c,i,j)
            Ensure m.SetSuppression2(0,2,Empty),"set height mate default suppressed"
            Ensure m.SetSuppression2(1,1,Empty),"activate height mate"
        Next
    Next
    stage="configuration save"
    GoToConfig CStr(names(3))
    Set c=assy.GetComponentByName(lockPin)
    e=c.SetSuppression2(0)
    ParkLimits
    GoToConfig CStr(names(1))
    SaveAssembly root & "Dual_Column_BackToBack_V8.SLDASM"
    stage="configuration audit"
    For j=0 To 3
        GoToConfig CStr(names(j))
        If j=3 Then ParkLimits
        Ensure doc.ForceRebuild3(False),"rebuild configuration"
        VerifyPose CStr(names(j)),j
        NativeInterference CStr(names(j))
        If j=1 Then
            ViewShot "Front_V8",Array(1#,0#,0#,0#,0#,-1#,0#,1#,0#)
            ViewShot "Side_V8",Array(0#,0#,-1#,-1#,0#,0#,0#,1#,0#)
            ViewShot "Top_Optics_V8",Array(1#,0#,0#,0#,1#,0#,0#,0#,1#)
            ViewShot "Isometric_V8",Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626)
        End If
        If j=0 Then RootShot
    Next
    GoToConfig CStr(names(1))
    Ensure doc.Save3(1,e,w),"save checked assembly"
    Note "FINAL SAVE e=" & e & " w=" & w
End Sub

Private Function InsertAt(ByVal name As String,ByVal pose As SldWorks.MathTransform) As SldWorks.Component2
    Set InsertAt=InsertFile(root & "Parts\" & name & ".SLDPRT",pose)
End Function

Private Function MakeHeight(ByVal anchor As SldWorks.Component2,ByVal follower As SldWorks.Component2,ByVal axis As Long,ByVal pos As Long) As SldWorks.Feature
    Dim z As Double
    z=pos*0.3
    If axis=2 Then
        z=0.9
        If pos=2 Then z=1.15
    End If
    Set MakeHeight=Mate(Plane(anchor,2),Plane(follower,2),IIf(z=0,0,5),"V8_Height_" & axis & "_" & pos,z,False)
End Function

Private Sub ParkLimits()
    Dim i As Long,m As SldWorks.Feature,d As Object,dist As Double,min As Double,max As Double
    For i=0 To 2
        Set m=assy.FeatureByName(limitNames(i))
        Ensure m.SetSuppression2(1,1,Empty),"activate Travel limit"
        Set d=m.GetDefinition
        dist=0.3: min=0: max=0.6
        If i=2 Then
            dist=0.9: min=0.65: max=1.15
        End If
        d.Distance=dist
        d.MinimumDistance=min
        d.MaximumDistance=max
        Ensure m.ModifyDefinition(d,doc,Nothing),"set limit nominal position"
        Set d=m.GetDefinition
        Note "LIMIT " & i & " start/min/max_mm=" & d.Distance*1000 & "/" & d.MinimumDistance*1000 & "/" & d.MaximumDistance*1000
    Next
End Sub

Private Function SidePose(ByVal side As Long,ByVal height As Double,ByVal isArm As Boolean) As SldWorks.MathTransform
    Dim v(15) As Double,data As Variant,u As SldWorks.MathUtility
    v(1)=side: v(3)=-side: v(8)=1
    v(9)=side*0.08: v(11)=height: v(12)=1
    If isArm Then
        v(3)=side: v(8)=-1
        v(9)=side*0.24434236825532
        v(10)=side*0.02444023436
        v(11)=height+0.36408885454
    End If
    data=v
    Set u=sw.GetMathUtility
    Set SidePose=u.CreateTransform(data)
End Function

Private Sub VerifyPose(ByVal label As String,ByVal pos As Long)
    Dim i As Long,k As Long,side As Long,c As SldWorks.Component2,t As SldWorks.MathTransform
    Dim key As Variant,item As Variant,value As Variant,desired As Variant,expected(2) As Double,z As Double
    z=0.3
    If pos=0 Then z=0
    If pos=2 Then z=0.6
    expected(0)=z: expected(1)=z: expected(2)=0.9
    If pos=2 Then expected(2)=1.15
    For i=0 To 2
        Set c=assy.GetComponentByName(trackNames(i))
        Set t=c.Transform2
        value=t.ArrayData
        Note "POSITION " & label & " group=" & i & " z_mm=" & value(11)*1000
        Ensure Abs(value(11)-expected(i))<0.00001,"wrong travel group position " & label
    Next
    For Each key In checkPose.Keys
        Set c=assy.GetComponentByName(CStr(key))
        If c.GetSuppression<>0 Then
            item=checkPose(key)
            i=item(0)
            side=i*2-1
            Set t=c.Transform2
            value=t.ArrayData
            If i<2 Then
                Set t=SidePose(side,expected(i),item(1)=2)
            Else
                Set t=Matrix(0,0,expected(i))
            End If
            desired=t.ArrayData
            For k=0 To 11
                Ensure Abs(value(k)-desired(k))<0.00001,"misplaced " & key & " index=" & k & " actual=" & value(k) & " expected=" & desired(k)
            Next
        End If
    Next
    Note "POSE VERIFIED " & label
End Sub

Private Sub NativeInterference(ByVal label As String)
    Dim manager As SldWorks.InterferenceDetectionMgr, hits As Variant, k As Variant,m As Variant,c As SldWorks.Component2
    Dim clash As SldWorks.Interference,s As String
    assy.ResolveAllLightWeightComponents False
    Set manager=assy.InterferenceDetectionManager
    manager.TreatCoincidenceAsInterference=False
    hits=manager.GetInterferences
    Note "INTERFERENCE " & label & " " & manager.GetInterferenceCount
    If IsArray(hits) Then
        For Each k In hits
            Set clash=k
            s="CLASH " & clash.Volume*1000000000#
            For Each m In clash.Components
                Set c=m
                s=s & " " & c.Name2
            Next
            Note s
        Next
    End If
    manager.Done
End Sub

Private Sub ViewShot(ByVal stem As String,ByVal rot As Variant)
    Dim view As SldWorks.ModelView,u As SldWorks.MathUtility,t As SldWorks.MathTransform
    Dim matrix(15) As Double,data As Variant,i As Long
    For i=0 To 8
        matrix(i)=rot(i)
    Next
    matrix(12)=1
    data=matrix
    Set u=sw.GetMathUtility
    Set t=u.CreateTransform(data)
    Set view=doc.ActiveView
    view.Orientation3=t
    doc.ViewZoomtofit2
    If doc.SaveBMP(root & "Screenshots\" & stem & ".bmp",2400,1680) Then Note "SCREEN " & stem
End Sub
Private Sub ImportPart(ByVal row As Variant)
    On Error GoTo Failed
    Dim p As SldWorks.ModelDoc2, options As Object, props As SldWorks.CustomPropertyManager
    Dim old As Boolean, changed As Boolean, e As Long, w As Long, file As String
    file=root & "Parts\" & row(0) & ".SLDPRT"
    If Len(Dir$(file))<>0 Then
        Note "Existing native part " & row(0)
        Exit Sub
    End If
    If row(5)="DualLeft" Or row(5)="DualRight" Then
        FileCopy root & "Parts\V5_XI1305_Single.SLDPRT",file
        Note "PART SAVED " & row(0) & " copied from the audited XI1305 solid"
        Exit Sub
    End If
    old=sw.GetUserPreferenceToggle(691)
    changed=True
    sw.SetUserPreferenceToggle 691,False
    Set options=sw.GetImportFileData(root & "STEP\" & row(0) & ".step")
    Set p=sw.LoadFile4(root & "STEP\" & row(0) & ".step","r",options,e)
    sw.SetUserPreferenceToggle 691,old
    changed=False
    Ensure Not p Is Nothing,"Import failed " & row(0) & " code=" & e
    If p.GetType=2 And row(5)="SingleArm" Then
        Dim oldSave As Long, converted As Boolean, runDoc As SldWorks.ModelDoc2
        oldSave=sw.GetUserPreferenceIntegerValue(201)
        sw.SetUserPreferenceIntegerValue 201,1
        Set runDoc=sw.ActivateDoc3(p.GetTitle,False,2,e)
        If Not runDoc Is Nothing Then Set p=runDoc
        e=0
        converted=p.Extension.SaveAs(file,0,1,Nothing,e,w)
        sw.SetUserPreferenceIntegerValue 201,oldSave
        Note "ARM SAVE-AS-PART " & converted & " e=" & e & " w=" & w
        Ensure Len(Dir$(file))>0 And e=0,"Could not flatten XI1305 to native multibody part"
        sw.CloseDoc p.GetTitle
        Set p=sw.OpenDoc6(file,1,1,"",e,w)
        Ensure Not p Is Nothing,"Cannot reopen XI1305 solid"
    End If
    Ensure p.GetType=1,"Expected part " & row(0)
    Set props=p.Extension.CustomPropertyManager("")
    props.Add3 "PartNumber",30,CStr(row(1)),2
    props.Add3 "Brand",30,CStr(row(2)),2
    props.Add3 "Spec",30,CStr(row(3)),2
    props.Add3 "Qty_Per_System",30,CStr(row(4)),2
    props.Add3 "ReleaseStatus",30,CStr(row(6)),2
    Dim nativePart As SldWorks.PartDoc, actual As Variant, didRebuild As Boolean
    Set nativePart=p
    Dim mat As String,cfg As SldWorks.Configuration
    If CStr(row(2))="Q355B" Or CStr(row(2))="EN 10210" Then
        Set cfg=p.ConfigurationManager.ActiveConfiguration
        nativePart.SetMaterialPropertyName2 cfg.Name,"E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat","AISI 1020"
    End If
    If CStr(row(2))="6061-T6" Or CStr(row(2))="7075-T6" Then
        Set cfg=p.ConfigurationManager.ActiveConfiguration
        nativePart.SetMaterialPropertyName2 cfg.Name,"E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat",IIf(CStr(row(2))="6061-T6","6061-T6 (SS)","7075-T6 (SN)")
    End If
    didRebuild=p.ForceRebuild3(False)
    actual=nativePart.GetBodies2(0,False)
    Ensure IsArray(actual),"Imported part has no solid bodies " & row(0)
    Note "PART REBUILD " & row(0) & " result=" & didRebuild & " needs=" & p.Extension.NeedsRebuild2 & " solids=" & UBound(actual)-LBound(actual)+1
    Dim saved As Boolean, current As SldWorks.ModelDoc2
    Set current=sw.ActivateDoc3(p.GetTitle,False,2,e)
    Note "PART ACTIVATE " & row(0) & " code=" & e
    If Not current Is Nothing Then Set p=current
    e=0
    saved=p.Extension.SaveAs(file,0,1,Nothing,e,w)
    Note "PART SAVE RESULT " & row(0) & " result=" & saved & " err=" & e & " warning=" & w
    Ensure saved,"Native save failed " & row(0) & " code=" & e
    Ensure e=0,"Native save code " & e
    Note "PART SAVED " & row(0) & " warning=" & w
    sw.CloseDoc p.GetTitle
    Exit Sub
Failed:
    Dim detail As String, code As Long
    code=Err.Number: detail=Err.Description
    If changed Then sw.SetUserPreferenceToggle 691,old
    Err.Raise code,,detail
End Sub


Private Sub NewAssembly()
    Set doc=sw.NewDocument("C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_assembly.asmdot",0,0,0)
    Ensure Not doc Is Nothing,"Missing assembly template"
    Set assy=doc
End Sub

Private Function InsertFile(ByVal file As String, ByVal xf As SldWorks.MathTransform) As SldWorks.Component2
    Dim names(0) As String, coordinateSystems(0) As String, files As Variant, sites As Variant, data As Variant, result As Variant
    Ensure InStr(1,file,root,vbTextCompare)=1,"Refuse any reference outside V5"
    names(0)=file
    files=names: sites=coordinateSystems: data=xf.ArrayData
    result=assy.AddComponents3((files),(data),(sites))
    Ensure IsArray(result),"Could not add " & file
    Set InsertFile=result(LBound(result))
    Note "INSERT " & file
End Function

Private Sub FixNativeComponent(ByVal c As SldWorks.Component2)
    Dim name As String
    name=c.GetSelectByIDString
    doc.ClearSelection2 True
    Ensure doc.Extension.SelectByID2(name,"COMPONENT",0,0,0,False,0,Nothing,0),"Could not select " & name
    assy.FixComponent
    doc.ClearSelection2 True
End Sub

Private Function Mate(ByVal a As Object, ByVal b As Object, ByVal kind As Long, ByVal name As String, ByVal d As Double, ByVal advanced As Boolean, Optional ByVal low As Double=0, Optional ByVal high As Double=0.6) As SldWorks.Feature
    Dim ends(1) As Object, data As Variant, spec As Object
    Set ends(0)=a
    Set ends(1)=b
    data=ends
    Note "MATE " & name
    Set spec=assy.CreateMateData(kind)
    Ensure Not spec Is Nothing,"Cannot create mate " & name
    spec.EntitiesToMate=data
    If kind<>16 Then spec.MateAlignment=0
    If kind=5 Then
        spec.IsAdvancedMate=advanced
        spec.Distance=d
        If advanced Then
            spec.MinimumDistance=low
            spec.MaximumDistance=high
        End If
    End If
    Set Mate=assy.CreateMate(spec)
    Ensure Not Mate Is Nothing,"Could not add mate " & name
    Mate.Name=name
End Function

Private Function Plane(ByVal c As SldWorks.Component2, ByVal axis As Long) As SldWorks.Feature
    Dim f As SldWorks.Feature, ref As SldWorks.RefPlane, xf As SldWorks.MathTransform, data As Variant
    Set f=c.FirstFeature
    Do While Not f Is Nothing
        If f.GetTypeName2="RefPlane" Then
            Set ref=f.GetSpecificFeature2
            Set xf=ref.Transform
            data=xf.ArrayData
            If Abs(data(6+axis))>0.999 Then
                Set Plane=f
                Exit Function
            End If
        End If
        Set f=f.GetNextFeature
    Loop
    Ensure False,"Missing datum plane on " & c.Name2
End Function

Private Function Matrix(ByVal x As Double, ByVal y As Double, ByVal z As Double) As SldWorks.MathTransform
    Dim v(15) As Double, data As Variant, u As SldWorks.MathUtility
    v(0)=1: v(4)=1: v(8)=1: v(9)=x: v(10)=y: v(11)=z: v(12)=1
    data=v
    Set u=sw.GetMathUtility
    Set Matrix=u.CreateTransform(data)
End Function

Private Sub GoToConfig(ByVal name As String)
    Dim c As SldWorks.Configuration
    Set c=doc.ConfigurationManager.ActiveConfiguration
    If c.Name<>name Then doc.ShowConfiguration2 name
    Set c=doc.ConfigurationManager.ActiveConfiguration
    Ensure c.Name=name,"Failed configuration activation " & name
    assy.ResolveAllLightWeightComponents False
End Sub


Private Sub SaveAssembly(ByVal file As String)
    Dim e As Long,w As Long
    Ensure InStr(1,file,root,vbTextCompare)=1,"Refuse write outside V5"
    Ensure doc.Extension.SaveAs(file,0,1,Nothing,e,w),"Assembly save failed " & file
    Ensure e=0,"Assembly save error " & e
    Note "ASSEMBLY SAVED " & file
End Sub

Private Sub Ensure(ByVal yes As Boolean, ByVal reason As String)
    If yes = False Then Err.Raise 4101,,reason
End Sub

Private Sub Note(ByVal line As String)
    Dim f As Integer
    If Len(root)=0 Then Exit Sub
    f=FreeFile
    Open root & "Audit\SolidWorks_V8_native.txt" For Append As #f
    Print #f,line
    Close #f
End Sub





Private Sub RootShot()
    ViewShot "Rear_Root_Full_V8",Array(-1#,0#,0#,0#,0#,1#,0#,1#,0#)
    Dim n As Variant,c As SldWorks.Component2,selected As Boolean
    doc.ClearSelection2 True
    For Each n In Array("V8_35_Tensioner_Block_L-1","V8_35_Tensioner_Block_R-1","V8_32_Root_Motor_Mount_L-1","V8_32_Root_Motor_Mount_R-1")
        Set c=assy.GetComponentByName(CStr(n))
        If Not c Is Nothing Then selected=doc.Extension.SelectByID2(c.GetSelectByIDString,"COMPONENT",0,0,0,True,0,Nothing,0)
    Next
    If selected Then doc.ViewZoomToSelection
    doc.ClearSelection2 True
    If doc.SaveBMP(root & "Screenshots\Rear_Tensioner_V8.bmp",2400,1680) Then Note "SCREEN Rear_Tensioner_V8"
End Sub



