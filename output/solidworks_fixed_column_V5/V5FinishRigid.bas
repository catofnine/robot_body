Attribute VB_Name = "V5FinishRigid"
Option Explicit
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc
Private root As String
Private phase As String

Public Sub Main()
    On Error GoTo Failed
    Dim rows As Collection,row As Variant,line As String,f As Integer,e As Long,w As Long
    Dim c As SldWorks.Component2,carrier As SldWorks.Component2,m As SldWorks.Feature,t As SldWorks.MathTransform
    Dim mode As Variant,wanted As Variant,i As Long,z As Double,actual As Variant,expected As Variant,status As Long
    Set sw=Application.SldWorks
    root="E:\research\robot_body\output\solidworks_fixed_column_V5\"
    Set rows=New Collection
    f=FreeFile
    Open root & "Audit\SolidWorks_Import.tsv" For Input As #f
    Do While Not EOF(f)
        Line Input #f,line
        row=Split(line,vbTab)
        If row(5)<>"Fixed" And row(0)<>"V5_06_Carrier" Then rows.Add row
    Loop
    Close #f
    Dim oldTemplate As String, oldDefault As Boolean, restore As Boolean
    oldTemplate=sw.GetUserPreferenceStringValue(8)
    oldDefault=sw.GetUserPreferenceToggle(111)
    restore=True
    sw.SetUserPreferenceToggle 111,True
    sw.SetUserPreferenceStringValue 8,"C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_part.prtdot"
    Set doc=sw.OpenDoc6(root & "Fixed_Column_V5.SLDASM",2,1,"",e,w)
    Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy=doc
    phase="add shell structures"
    GoToConfig "V5_Middle"
    assy.EditAssembly
    Set carrier=assy.GetComponentByName("V5_06_Carrier-1")
    Dim shell As Variant
    For Each shell In Array( _
        "V5_22_Torso_Tray|V5-22|7075-T6|Prototype carrier bracket|1|DualShell|Prototype; loads pending", _
        "V5_23_Torso_Shoulder_Shelf|V5-23|7075-T6|420-mm shoulder centers; XI1305 PCD110|1|DualShell|Prototype; loads pending", _
        "V5_25_Torso_Cover|V5-25|Supplier TBD|Nonstructural torso cover|1|DualShell|Prototype envelope")
        row=Split(CStr(shell),"|")
        ImportPart row
        Dim current As SldWorks.ModelDoc2
        Set current=sw.ActivateDoc3(doc.GetTitle,False,2,e)
        Set c=InsertFile(root & "Parts\" & row(0) & ".SLDPRT",Matrix(0,0,0.3))
        Set m=Mate(carrier,c,16,"Rigid_" & CStr(row(0)),0,False)
        Ensure m.SetSuppression2(1,2,Empty),"Enable shell mate " & row(0)
        rows.Add row
        Note "RIGID shell imported " & row(0)
    Next
    phase="validate rigid offsets and collisions"
    wanted=Array(0#,0.3,0.6,0.3,0.3,0.3)
    i=0
    For Each mode In Array("V5_Lowest","V5_Middle","V5_Highest","V5_Travel","SingleArm_Mode","DualArm_Torso_Mode")
        GoToConfig CStr(mode)
        ApplyMode rows,CStr(mode)="DualArm_Torso_Mode"
        If CStr(mode)="V5_Travel" Then
            Dim limits As Object
            Set m=assy.FeatureByName("Travel_Limit_0_to_600_mm")
            Set limits=m.GetDefinition
            limits.Distance=0.3
            limits.MinimumDistance=0#
            limits.MaximumDistance=0.6
            Ensure m.ModifyDefinition(limits,doc,Nothing),"Set final travel starting height"
        End If
        doc.ForceRebuild3 False
        Set carrier=assy.GetComponentByName("V5_06_Carrier-1")
        Set t=carrier.Transform2
        actual=t.ArrayData
        z=actual(11)
        Ensure Abs(z-CDbl(wanted(i)))<0.00001,"Wrong carrier positions " & mode & " actual " & z*1000
        For Each row In rows
            Set c=assy.GetComponentByName(CStr(row(0)) & "-1")
            If c.GetSuppression<>0 Then
                Set t=c.Transform2
                actual=t.ArrayData
                Set t=ExpectedTransform(row,z)
                expected=t.ArrayData
                ValidateTransform CStr(mode),CStr(row(0)),actual,expected
            End If
        Next
        Note "RIGID VALIDATED ALL ACTIVE PARTS " & mode & " mm=" & z*1000
        CheckAssembly CStr(mode)
        If mode="V5_Lowest" Or mode="V5_Highest" Then Render CStr(mode)
        If mode="SingleArm_Mode" Then Render "Single_Column_V5"
        If mode="DualArm_Torso_Mode" Then Render "DualArm_Torso_Mode"
        i=i+1
    Next
    GoToConfig "SingleArm_Mode"
    Ensure doc.Save3(1,e,w),"Save corrected native column"
    Note "RIGID COLUMN SAVED e=" & e & " w=" & w
    phase="verify corrected testbed"
    Set doc=sw.OpenDoc6(root & "Dual_Column_Testbed_V5.SLDASM",2,1,"",e,w)
    Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy=doc
    For Each mode In Array("Both_Lowest","Both_Middle","Both_Highest")
        GoToConfig CStr(mode)
        assy.ResolveAllLightWeightComponents False
        CheckAssembly "RIGID " & mode
    Next
    GoToConfig "Both_Middle"
    Render "Dual_Column_Testbed_V5"
    Ensure doc.Save3(1,e,w),"Save corrected testbed"
    Note "RIGID TESTBED SAVED e=" & e & " w=" & w
    sw.SetUserPreferenceStringValue 8,oldTemplate
    sw.SetUserPreferenceToggle 111,oldDefault
    Exit Sub
Failed:
    Note "RIGID ERROR " & phase & " " & Err.Number & " " & Err.Description
    If restore Then
        sw.SetUserPreferenceStringValue 8,oldTemplate
        sw.SetUserPreferenceToggle 111,oldDefault
    End If
End Sub

Private Function ExpectedTransform(ByVal row As Variant,ByVal z As Double) As SldWorks.MathTransform
    If row(5)="SingleArm" Then
        Set ExpectedTransform=WallArm(0,z)
    ElseIf row(5)="DualLeft" Or row(5)="DualRight" Then
        Set ExpectedTransform=ShoulderArm(CStr(row(5)),z)
    Else
        Set ExpectedTransform=Matrix(0,0,z)
    End If
End Function

Private Sub ValidateTransform(ByVal cfg As String,ByVal code As String,ByVal actual As Variant,ByVal expected As Variant)
    Dim i As Long
    For i=0 To 11
        Ensure Abs(actual(i)-expected(i))<0.00001,"Pose mismatch " & cfg & " " & code & " matrix " & i & " actual=" & actual(i) & " target=" & expected(i)
    Next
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
    props.Add3 "Qty_Per_Column",30,CStr(row(4)),2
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

Private Sub BuildColumn(ByVal table As Collection)
    Dim row As Variant, c As SldWorks.Component2, carrier As SldWorks.Component2
    Dim base As SldWorks.Component2, m As SldWorks.Feature, limit As SldWorks.Feature
    Dim saved(2) As SldWorks.Feature, cfg As SldWorks.Configuration
    Dim poses As Variant, name As Variant, i As Long
    Ensure Len(Dir$(root & "Fixed_Column_V5.SLDASM"))=0,"Existing V5 assembly; preserve it"
    Note "Creating new native assembly"
    NewAssembly
    Set base=InsertFile(root & "Parts\V5_01_Base.SLDPRT",Matrix(0,0,0))
    FixNativeComponent base
    Set carrier=InsertFile(root & "Parts\V5_06_Carrier.SLDPRT",Matrix(0,0,0.3))
    For Each row In table
        If row(0)<>"V5_01_Base" And row(0)<>"V5_06_Carrier" Then
            If row(5)="SingleArm" Then
                Set c=InsertFile(root & "Parts\" & row(0) & ".SLDPRT",WallArm(0,0.3))
            ElseIf row(5)="DualLeft" Or row(5)="DualRight" Then
                Set c=InsertFile(root & "Parts\" & row(0) & ".SLDPRT",ShoulderArm(CStr(row(5)),0.3))
            ElseIf row(5)="Fixed" Then
                Set c=InsertFile(root & "Parts\" & row(0) & ".SLDPRT",Matrix(0,0,0))
            Else
                Dim current As SldWorks.ModelDoc2
        Set current=sw.ActivateDoc3(doc.GetTitle,False,2,e)
        Set c=InsertFile(root & "Parts\" & row(0) & ".SLDPRT",Matrix(0,0,0.3))
            End If
            If row(5)="Fixed" Then
                FixNativeComponent c
            Else
                Set m=Mate(carrier,c,16,"Lock_" & CStr(row(0)),0,False)
            End If
        End If
    Next
    Set m=Mate(Plane(base,0),Plane(carrier,0),0,"Guide_X",0,False)
    Set m=Mate(Plane(base,1),Plane(carrier,1),0,"Guide_Y",0,False)
    Set limit=Mate(Plane(base,2),Plane(carrier,2),5,"Travel_Limit_0_to_600_mm",0.3,True)
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    cfg.Name="V5_Travel"
    For Each name In Array("V5_Lowest","V5_Middle","V5_Highest","SingleArm_Mode","DualArm_Torso_Mode")
        Set cfg=doc.ConfigurationManager.AddConfiguration2(CStr(name),"V5 concept geometry","",0,"","",True)
        Ensure Not cfg Is Nothing,"Create configuration " & name
    Next
    poses=Array(0#,0.3,0.6)
    For i=0 To 2
            Dim checks As Variant
        checks=Array("V5_Lowest","V5_Middle","V5_Highest")
        GoToConfig CStr(checks(i))
        assy.ResolveAllLightWeightComponents False
        Set base=assy.GetComponentByName("V5_01_Base-1")
        Set carrier=assy.GetComponentByName("V5_06_Carrier-1")
        Ensure Not base Is Nothing And Not carrier Is Nothing,"Reacquire components in " & CStr(checks(i))
        Ensure limit.SetSuppression2(0,1,Empty),"Suppress travel limit for fixed check"
        If i=0 Then
            Set saved(i)=Mate(Plane(base,2),Plane(carrier,2),0,"Height_0",0,False)
        Else
            Set saved(i)=Mate(Plane(base,2),Plane(carrier,2),5,"Height_" & poses(i)*1000,CDbl(poses(i)),False)
        End If
        Ensure saved(i).SetSuppression2(0,2,Empty),"Isolate height mate"
        Ensure saved(i).SetSuppression2(1,1,Empty),"Enable current height mate"
    Next
    For Each name In Array("SingleArm_Mode","DualArm_Torso_Mode")
        GoToConfig CStr(name)
        Ensure limit.SetSuppression2(0,1,Empty),"Suppress travel limit for mode"
        Ensure saved(1).SetSuppression2(1,1,Empty),"Set mode middle height"
    Next
    For Each name In Array("V5_Lowest","V5_Middle","V5_Highest","V5_Travel","SingleArm_Mode","DualArm_Torso_Mode")
        GoToConfig CStr(name)
        ApplyMode table,CStr(name)="DualArm_Torso_Mode"
        CheckAssembly CStr(name)
    Next
    GoToConfig "SingleArm_Mode"
    ViewPNG "Single_Column_V5"
    GoToConfig "DualArm_Torso_Mode"
    ViewPNG "Dual_Arm_Torso_V5"
    GoToConfig "SingleArm_Mode"
    SaveAssembly root & "Fixed_Column_V5.SLDASM"
End Sub

Private Sub BuildTestbed()
    Dim left As SldWorks.Component2, right As SldWorks.Component2, cfg As SldWorks.Configuration
    Ensure Len(Dir$(root & "Dual_Column_Testbed_V5.SLDASM"))=0,"Existing testbed; preserve it"
    Note "Creating new native assembly"
    NewAssembly
    Set left=InsertFile(root & "Fixed_Column_V5.SLDASM",Matrix(-0.35,0,0))
    Set right=InsertFile(root & "Fixed_Column_V5.SLDASM",Matrix(0.35,0,0))
    FixNativeComponent left
    FixNativeComponent right
    left.ReferencedConfiguration="SingleArm_Mode"
    right.ReferencedConfiguration="SingleArm_Mode"
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    cfg.Name="Both_Middle"
    CheckAssembly "Dual testbed both middle"
    ViewPNG "Dual_Column_Testbed_V5"
    SaveAssembly root & "Dual_Column_Testbed_V5.SLDASM"
End Sub

Private Sub NewAssembly()
    Set doc=sw.NewDocument("C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_assembly.asmdot",0,0,0)
    Ensure Not doc Is Nothing,"Missing assembly template"
    Set assy=doc
End Sub

Private Sub ApplyMode(ByVal table As Collection, ByVal dual As Boolean)
    Dim row As Variant, c As SldWorks.Component2, wanted As Long, state As Long
    For Each row In table
        If row(5)="SingleArm" Or Left$(row(5),4)="Dual" Then
            Set c=assy.GetComponentByName(CStr(row(0)) & "-1")
            Ensure Not c Is Nothing,"Missing mode component " & row(0)
            wanted=2
            If (Left$(row(5),4)="Dual") Xor dual Then wanted=0
            state=c.SetSuppression2(wanted)
        End If
    Next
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

Private Function Mate(ByVal a As Object, ByVal b As Object, ByVal kind As Long, ByVal name As String, ByVal d As Double, ByVal advanced As Boolean) As SldWorks.Feature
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
            spec.MinimumDistance=0#
            spec.MaximumDistance=0.6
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

Private Function WallArm(ByVal x As Double, ByVal z As Double) As SldWorks.MathTransform
    Dim v(15) As Double, data As Variant, u As SldWorks.MathUtility
    v(0)=1: v(4)=-1: v(8)=-1: v(12)=1
    v(9)=x+0.02444023436: v(10)=-0.182+0.01765763174468: v(11)=z+0.38-0.01591114546
    data=v
    Set u=sw.GetMathUtility
    Set WallArm=u.CreateTransform(data)
End Function

Private Function ShoulderArm(ByVal side As String, ByVal z As Double) As SldWorks.MathTransform
    Dim v(15) As Double, data As Variant, u As SldWorks.MathUtility, x As Double
    x=0.21
    If side="DualLeft" Then x=-x
    v(0)=-1: v(5)=1: v(7)=1: v(12)=1
    v(9)=x-0.02444023436: v(10)=-0.303+0.01591114546: v(11)=z+0.442-0.01765763174468
    data=v
    Set u=sw.GetMathUtility
    Set ShoulderArm=u.CreateTransform(data)
End Function

Private Sub GoToConfig(ByVal name As String)
    Dim c As SldWorks.Configuration
    Set c=doc.ConfigurationManager.ActiveConfiguration
    If c.Name<>name Then doc.ShowConfiguration2 name
    Set c=doc.ConfigurationManager.ActiveConfiguration
    Ensure c.Name=name,"Failed configuration activation " & name
End Sub

Private Sub CheckAssembly(ByVal name As String)
    Dim manager As SldWorks.InterferenceDetectionMgr, hits As Variant
    Dim clash As SldWorks.Interference, item As Variant, members As Variant, piece As Variant
    Dim c As SldWorks.Component2, line As String
    Dim rebuildOk As Boolean
    rebuildOk=doc.ForceRebuild3(False)
    Note "REBUILD " & name & " result=" & rebuildOk & " needs=" & doc.Extension.NeedsRebuild2
    Dim location As Variant, xform As SldWorks.MathTransform
    Set c=assy.GetComponentByName("V5_06_Carrier-1")
    If Not c Is Nothing Then
        Set xform=c.Transform2
        location=xform.ArrayData
        Note "CARRIER " & name & " mm=" & location(9)*1000 & "," & location(10)*1000 & "," & location(11)*1000
    End If
    assy.ResolveAllLightWeightComponents False
    Set manager=assy.InterferenceDetectionManager
    manager.TreatCoincidenceAsInterference=False
    hits=manager.GetInterferences
    Note "CONFIG " & name & " INTERFERENCE " & manager.GetInterferenceCount
    If IsArray(hits) Then
        For Each item In hits
            Set clash=item
            members=clash.Components
            line="CLASH " & name & " mm3=" & clash.Volume*1000000000#
            For Each piece In members
                Set c=piece
                line=line & " " & c.Name2
            Next
            Note line
        Next
    End If
    manager.Done
End Sub

Private Sub ViewPNG(ByVal name As String)
    doc.ShowNamedView2 "*Isometric",7
    doc.ViewZoomtofit2
    If doc.SaveBMP(root & "Screenshots\" & name & ".bmp",2200,1600) Then Note "SCREEN " & name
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
    Open root & "Audit\SolidWorks_V5_native.txt" For Append As #f
    Print #f,line
    Close #f
End Sub


Private Sub Render(ByVal stem As String)
    Dim view As SldWorks.ModelView, util As SldWorks.MathUtility, orientation As SldWorks.MathTransform
    Dim rot As Variant, matrix(15) As Double, values As Variant, i As Long
    rot=Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626)
    For i=0 To 8
        matrix(i)=rot(i)
    Next
    matrix(12)=1
    values=matrix
    Set util=Sw.GetMathUtility
    Set orientation=util.CreateTransform(values)
    Set view=Doc.ActiveView
    view.Orientation3=orientation
    Doc.ViewZoomtofit2
    If Doc.SaveBMP(Root & "Screenshots\" & stem & ".bmp",2200,1600) Then Note "SCREEN " & stem & " refreshed"
End Sub




