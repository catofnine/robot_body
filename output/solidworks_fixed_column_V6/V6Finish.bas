Attribute VB_Name = "V6Finish"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V6\"
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc
Private stage As String
Private trackNames(2) As String
Private limitNames(2) As String
Private checkPose As Object

Public Sub Main()
    On Error GoTo Failed
    Dim rows As Collection,r As Variant,n As Variant,baseName As String,newPath As String
    Dim prevPart As String,prevToggle As Boolean,e As Long,w As Long
    Dim names As Variant,j As Long,mat As String,rc As Boolean
    Dim c As SldWorks.Component2,p As SldWorks.ModelDoc2, d As SldWorks.PartDoc,cfg As SldWorks.Configuration,db As String
    Dim hits As Variant,f As SldWorks.Feature
    Dim opened As Boolean
    Set sw=Application.SldWorks
    stage="material and corrected parts"
    prevPart=sw.GetUserPreferenceStringValue(8)
    prevToggle=sw.GetUserPreferenceToggle(111)
    sw.SetUserPreferenceToggle 111,True
    sw.SetUserPreferenceStringValue 8,"C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_part.prtdot"
    Set rows=ReadRows("New_Corrected.tsv")
    For Each r In rows
        If InStr(1,r(0),"_Final")>0 Then ImportPart r
    Next
    sw.SetUserPreferenceStringValue 8,prevPart
    sw.SetUserPreferenceToggle 111,prevToggle
    stage="replace gussets and verify"
    Set doc=sw.OpenDoc6(root & "Dual_Column_BackToBack_V6.SLDASM",2,1,"",e,w)
    Ensure Not doc Is Nothing,"cannot open native V6 assembly " & e
    Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy=doc
    assy.EditAssembly
    GoToConfig "V6_Arms_Middle_Panel_Mid"
    For Each n In Array("L","R")
        baseName="V6_15_Outer_Gusset_Side" & n
        Set c=assy.GetComponentByName(baseName & "_Coped-1")
        If c Is Nothing Then Set c=assy.GetComponentByName(baseName & "-1")
        If Not c Is Nothing Then
            doc.ClearSelection2 True
            Ensure doc.Extension.SelectByID2(c.GetSelectByIDString,"COMPONENT",0,0,0,False,0,Nothing,0),"select " & baseName
            newPath=root & "Parts\" & baseName & "_Final.SLDPRT"
            Ensure assy.ReplaceComponents(newPath,"",True,False),"replace " & baseName
            Set c=assy.GetComponentByName(baseName & "_Final-1")
            Ensure Not c Is Nothing,"replacement occurrence missing"
            FixNativeComponent c
            Note "REPLACED " & baseName
        End If
    Next
    Ensure doc.Save3(1,e,w),"save replacements"
    Note "CHECKPOINT after replacements e=" & e
    Set checkPose=CreateObject("Scripting.Dictionary")
    Dim all As Variant,key As Variant,occ As String,joint As Long,planeId As Variant,t As SldWorks.MathTransform,values As Variant
    all=assy.GetComponents(True)
    For Each key In all
        Set c=key
        Ensure InStr(1,c.GetPathName,root & "Parts\",vbTextCompare)=1,"component reference outside V6: " & c.GetPathName
        occ=c.Name2
        If InStr(occ,"V6_06_Carrier")>0 Then
            Set t=c.Transform2
            values=t.ArrayData
            joint=IIf(values(9)<0,0,1)
            trackNames(joint)=occ
        ElseIf InStr(occ,"V6_29_Panel_Carriage")>0 Then
            trackNames(2)=occ
        ElseIf InStr(occ,"V6_30_Control_Panel")>0 Or InStr(occ,"V6_31_Panel_Lock_Pin")>0 Then
            checkPose.Add occ,Array(2,3)
        ElseIf InStr(occ,"_Block_")>0 Or InStr(occ,"V6_11_")=1 Or InStr(occ,"V6_17_")=1 Or InStr(occ,"V6_20_")=1 Or InStr(occ,"V6_12_")=1 Or InStr(occ,"V6_XI1305_")=1 Then
            Set t=c.Transform2
            values=t.ArrayData
            joint=IIf(values(9)<0,0,1)
            checkPose.Add occ,Array(joint,IIf(InStr(occ,"XI1305")>0,2,1))
        End If
    Next
    For j=0 To 2
        Ensure Len(trackNames(j))>0,"missing travel group " & j
        limitNames(j)="V6_Travel_Limit_" & j
    Next
    names=Array("V6_Arms_Lowest_Panel_Mid","V6_Arms_Middle_Panel_Mid","V6_Arms_Highest_Panel_Top","V6_Interactive_Travel")
    For j=0 To 3
        GoToConfig CStr(names(j))
        If j=3 Then ParkLimits
        rc=doc.ForceRebuild3(False)
        Note "FINAL REBUILD " & names(j) & " result=" & rc & " needs=" & doc.Extension.NeedsRebuild2
        Ensure rc And doc.Extension.NeedsRebuild2=0,"rebuild on " & names(j)
        VerifyPose CStr(names(j)),j
        NativeInterference CStr(names(j))
        If j=1 Then
            ViewShot "Front_V6",Array(1#,0#,0#,0#,0#,-1#,0#,1#,0#)
            ViewShot "Side_V6",Array(0#,0#,-1#,-1#,0#,0#,0#,1#,0#)
            ViewShot "Top_V6",Array(1#,0#,0#,0#,1#,0#,0#,0#,1#)
            ViewShot "Isometric_V6",Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626)
        End If
    Next
    GoToConfig CStr(names(1))
    Ensure doc.Save3(1,e,w),"final save"
    Note "CORRECTED FINAL SAVE e=" & e & " w=" & w
    GoToConfig CStr(names(2))
    ViewShot "Rear_Panel_V6",Array(-1#,0#,0#,0#,0#,1#,0#,1#,0#)
    doc.ViewZoomTo2 -0.17,0.08,0.55,0.17,0.19,1.26
    If doc.SaveBMP(root & "Screenshots\Rear_Slot_Detail_V6.bmp",2400,1680) Then Note "SCREEN Rear_Slot_Detail_V6"
    Exit Sub
Failed:
    Note "CORRECTED ERROR " & stage & " " & Err.Number & " " & Err.Description
End Sub
Private Function ReadRows(ByVal stem As String) As Collection
    Dim f As Integer,s As String,r As Variant
    Set ReadRows=New Collection
    f=FreeFile
    Open root & "Audit\" & stem For Input As #f
    Do While Not EOF(f)
        Line Input #f,s
        r=Split(s,vbTab)
        Ensure UBound(r)=6 And Left$(r(0),3)="V6_","invalid input row"
        ReadRows.Add r
    Loop
    Close #f
End Function

Private Sub BuildV6(ByVal pending As Collection,ByVal reused As Collection)
    Dim base As SldWorks.Component2,c As SldWorks.Component2,anchor As SldWorks.Component2,m As SldWorks.Feature
    Dim ref(2) As SldWorks.Component2, moving(2) As SldWorks.Component2,pi(2) As String
    Dim side As Long,i As Long,j As Long,role As Long,r As Variant,names As Variant,e As Long,w As Long
    Dim cfg As SldWorks.Configuration,t As SldWorks.MathTransform,tag As String,lockPin As String
    Set checkPose=CreateObject("Scripting.Dictionary")
    Ensure Len(Dir$(root & "Dual_Column_BackToBack_V6.SLDASM"))=0,"V6 output exists"
    NewAssembly
    For Each r In pending
        If LCase$(r(5))="false" Then
            Set c=InsertAt(CStr(r(0)),Matrix(0,0,0))
            FixNativeComponent c
            If r(0)="V6_01_Unified_Base" Then Set base=c
        End If
    Next
    For i=0 To 1
        side=2*i-1
        tag=IIf(i=0,"L","R")
        For Each r In reused
            If r(5)="Fixed" Then
                Set c=InsertAt(CStr(r(0)),SidePose(side,0,False))
                FixNativeComponent c
                If r(0)="V6_02_Column" Then Set ref(i)=c
            End If
        Next
        Set moving(i)=InsertAt("V6_06_Carrier",SidePose(side,0.3,False))
        trackNames(i)=moving(i).Name2
        For Each r In reused
            If r(5)<>"Fixed" And r(0)<>"V6_06_Carrier" Then
                role=1
                If r(5)="SingleArm" Then role=2
                Set c=InsertAt(CStr(r(0)),SidePose(side,0.3,role=2))
                Set m=Mate(moving(i),c,16,"V6_Rigid_" & tag & "_" & r(0),0,False)
                checkPose.Add c.Name2,Array(i,role)
            End If
        Next
    Next
    Set ref(2)=base
    Set moving(2)=InsertAt("V6_29_Panel_Carriage",Matrix(0,0,0.9))
    trackNames(2)=moving(2).Name2
    Set c=InsertAt("V6_30_Control_Panel",Matrix(0,0,0.9))
    Set m=Mate(moving(2),c,16,"V6_Rigid_Screen",0,False)
    checkPose.Add c.Name2,Array(2,3)
    Set c=InsertAt("V6_31_Panel_Lock_Pin",Matrix(0,0,0.9))
    lockPin=c.Name2
    Set m=Mate(moving(2),c,16,"V6_Rigid_Pin",0,False)
    checkPose.Add c.Name2,Array(2,3)
    For i=0 To 2
        pi(i)=ref(i).Name2
        Set m=Mate(Plane(ref(i),0),Plane(moving(i),0),0,"V6_Guide0_" & i,0,False)
        Set m=Mate(Plane(ref(i),1),Plane(moving(i),1),0,"V6_Guide1_" & i,0,False)
        limitNames(i)="V6_Travel_Limit_" & i
        If i=2 Then
            Set m=Mate(Plane(ref(i),2),Plane(moving(i),2),5,limitNames(i),0.9,True,0.65,1.15)
        Else
            Set m=Mate(Plane(ref(i),2),Plane(moving(i),2),5,limitNames(i),0.3,True,0,0.6)
        End If
    Next
    names=Array("V6_Arms_Lowest_Panel_Mid","V6_Arms_Middle_Panel_Mid","V6_Arms_Highest_Panel_Top","V6_Interactive_Travel")
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    cfg.Name=CStr(names(3))
    For i=0 To 2
        Set cfg=doc.ConfigurationManager.AddConfiguration2(CStr(names(i)),"V6 stationary verification","",0,"","",True)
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
    SaveAssembly root & "Dual_Column_BackToBack_V6.SLDASM"
    stage="configuration audit"
    For j=0 To 3
        GoToConfig CStr(names(j))
        If j=3 Then ParkLimits
        doc.ForceRebuild3 False
        VerifyPose CStr(names(j)),j
        NativeInterference CStr(names(j))
        If j=1 Then
            ViewShot "Front_V6",Array(1#,0#,0#,0#,0#,-1#,0#,1#,0#)
            ViewShot "Side_V6",Array(0#,0#,-1#,-1#,0#,0#,0#,1#,0#)
            ViewShot "Top_V6",Array(1#,0#,0#,0#,1#,0#,0#,0#,1#)
            ViewShot "Isometric_V6",Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626)
        End If
        If j=2 Then ViewShot "Rear_Panel_V6",Array(-1#,0#,0#,0#,0#,1#,0#,1#,0#)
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
    Set MakeHeight=Mate(Plane(anchor,2),Plane(follower,2),IIf(z=0,0,5),"V6_Height_" & axis & "_" & pos,z,False)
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
    Open root & "Audit\SolidWorks_V6_native.txt" For Append As #f
    Print #f,line
    Close #f
End Sub







Public Sub Materials()
    On Error GoTo Failure
    Dim rows As Collection,r As Variant,steel As String,mat As String,stored As String
    Dim p As SldWorks.ModelDoc2,d As SldWorks.PartDoc,cfg As SldWorks.Configuration
    Dim e As Long,w As Long,ok As Boolean,b As Variant
    Set sw=Application.SldWorks
    Set rows=ReadRows("New_Corrected.tsv")
    steel="E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat"
    For Each r In rows
        mat=""
        If r(2)="Q355B" Then mat="AISI 1020"
        If r(2)="6061-T6" Then mat="6061-T6 (SS)"
        If InStr(1,r(2),"7075-T6")=1 Then mat="7075-T6 (SN)"
        If Len(mat)>0 Then
            Set p=sw.OpenDoc6(root & "Parts\" & r(0) & ".SLDPRT",1,1,"",e,w)
            Ensure Not p Is Nothing,"cannot open material candidate " & r(0)
            Set d=p
            Set cfg=p.ConfigurationManager.ActiveConfiguration
            d.SetMaterialPropertyName2 cfg.Name,steel,mat
            b=d.GetBodies2(0,False)
            Ensure IsArray(b),"no material solids " & r(0)
            ok=p.ForceRebuild3(False)
            If ok Then ok=p.Save3(1,e,w)
            Ensure e=0 And ok,"cannot save part material " & r(0)
            Note "MATERIAL " & r(0) & " " & d.GetMaterialPropertyName2(cfg.Name,stored)
            sw.CloseDoc p.GetTitle
        End If
    Next
    Exit Sub
Failure:
    Note "MATERIAL ERROR " & Err.Number & " " & Err.Description
End Sub

Public Sub Probe()
    On Error GoTo Failure
    Dim f As String,e As Long,w As Long,group As Long,tgt As Variant,delta As Double
    Dim v As Variant,a As Variant,i As Long,goal(15) As Double,t As SldWorks.MathTransform,u As SldWorks.MathUtility
    Dim c As SldWorks.Component2,driver As SldWorks.DragOperator,ok As Boolean,before As Double
    Set sw=Application.SldWorks
    f=root & "Audit\V6_Motion_Probe.SLDASM"
    If Len(Dir$(f))=0 Then FileCopy root & "Dual_Column_BackToBack_V6.SLDASM",f
    Set doc=sw.OpenDoc6(f,2,3,"V6_Interactive_Travel",e,w)
    Ensure Not doc Is Nothing,"motion probe could not open"
    Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy=doc
    GoToConfig "V6_Interactive_Travel"
    assy.EditAssembly
    Set u=sw.GetMathUtility
    For group=0 To 2
        If group=2 Then
            Set c=assy.GetComponentByName("V6_29_Panel_Carriage-1")
            a=Array(0.8,0.64,1.16)
        Else
            Set c=assy.GetComponentByName("V6_06_Carrier-" & (group+1))
            a=Array(0.2,-0.01,0.61)
        End If
        For Each tgt In a
            Set t=c.Transform2
            v=t.ArrayData
            before=v(11)
            For i=0 To 15
                goal(i)=v(i)
            Next
            goal(11)=CDbl(tgt)
            v=goal
            Set t=u.CreateTransform(v)
            ok=c.SetTransformAndSolve2(t)
            Set t=c.Transform2
            v=t.ArrayData
            Note "PROBE SOLVE group=" & group & " target_mm=" & tgt*1000 & " before_mm=" & before*1000 & " actual_mm=" & v(11)*1000 & " result=" & ok
            If Abs(v(11)-before)<0.000001 Then
                Set driver=assy.GetDragOperator
                ok=driver.AddComponent(c,False)
                driver.UseAbsoluteTransform=False
                driver.TransformType=0
                driver.DragMode=2
                If ok Then ok=driver.BeginDrag
                If ok Then
                    Set t=Matrix(0,0,CDbl(tgt)-before)
                    ok=driver.DragAsUI(t)
                    driver.EndDrag
                End If
                Set t=c.Transform2
                v=t.ArrayData
                Note "PROBE DRAG group=" & group & " target_mm=" & tgt*1000 & " actual_mm=" & v(11)*1000 & " result=" & ok
            End If
        Next
    Next
    sw.CloseDoc doc.GetTitle
    Note "PROBE CLOSED WITHOUT SAVE"
    Exit Sub
Failure:
    Note "PROBE ERROR " & Err.Number & " " & Err.Description
End Sub

