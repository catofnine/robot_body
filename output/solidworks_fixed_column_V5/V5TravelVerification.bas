Attribute VB_Name = "V5TravelVerification"
Option Explicit
Private Const Root As String = "E:\research\robot_body\output\solidworks_fixed_column_V5\"
Private Sw As SldWorks.SldWorks
Private Doc As SldWorks.ModelDoc2
Private Assembly As SldWorks.AssemblyDoc

Public Sub Main()
    On Error GoTo Failed
    Set Sw=Application.SldWorks
    OpenAssembly "Fixed_Column_V5"
    Dim cfgName As Variant, target As Variant, mate As SldWorks.Feature, limit As Object
    For Each cfgName In Array("V5_Lowest","V5_Middle","V5_Highest","V5_Travel","SingleArm_Mode","DualArm_Torso_Mode")
        GoConfiguration CStr(cfgName)
        If CStr(cfgName)="SingleArm_Mode" Or CStr(cfgName)="DualArm_Torso_Mode" Then SetupMiddle CStr(cfgName)
        Note "NATIVE VALIDATE " & cfgName
        CheckPaths
        CheckFeatures
        CountHits CStr(cfgName)
    Next
    GoConfiguration "V5_Travel"
    Set mate=Assembly.FeatureByName("Travel_Limit_0_to_600_mm")
    If mate Is Nothing Then Err.Raise 4101, , "Missing travel limit"
    Dim m As SldWorks.Feature, label As Variant, changed As Boolean, state As Variant
    For Each label In Array("Height_0","Height_300","Height_600","Travel_Limit_0_to_600_mm")
        Set m=Assembly.FeatureByName(CStr(label))
        If Not m Is Nothing Then
            If CStr(label)="Travel_Limit_0_to_600_mm" Then
                changed=m.SetSuppression2(1,1,Empty)
            Else
                changed=m.SetSuppression2(0,1,Empty)
            End If
            state=m.IsSuppressed2(1,Empty)
            If IsArray(state) Then Note "NATIVE TRAVEL MATE " & label & " suppressed=" & state(LBound(state)) & " changed=" & changed
        End If
    Next
    Doc.ForceRebuild3 False
    Set limit=mate.GetDefinition
    Note "NATIVE LIMIT mm=" & limit.MinimumDistance*1000 & "/" & limit.MaximumDistance*1000
    For Each target In Array(0.3,0.05,-0.01,0.3,0.55,0.61,0.3)
        CheckMotion CDbl(target)
    Next
    GoConfiguration "SingleArm_Mode"
    Render "Single_Column_V5"
    SaveCurrent "column"
    OpenAssembly "Dual_Column_Testbed_V5"
    Dim testCfg As Variant, configs As Variant, idx As Long
    Dim children As Variant, piece As Variant, c As SldWorks.Component2
    Dim t As SldWorks.MathTransform, a As Variant, cfg As SldWorks.Configuration
    configs=Array("V5_Lowest","V5_Middle","V5_Highest")
    idx=0
    For Each testCfg In Array("Both_Lowest","Both_Middle","Both_Highest")
        Set cfg=Doc.GetConfigurationByName(CStr(testCfg))
        If cfg Is Nothing Then Set cfg=Doc.ConfigurationManager.AddConfiguration2(CStr(testCfg),"Equal lift height","",0,"","",True)
        GoConfiguration CStr(testCfg)
        children=Assembly.GetComponents(True)
        For Each piece In children
            Set c=piece
            c.ReferencedConfiguration=CStr(configs(idx))
            Set t=c.Transform2
            a=t.ArrayData
            Note "NATIVE TESTBED " & testCfg & " " & c.Name2 & " config=" & c.ReferencedConfiguration & " x_mm=" & a(9)*1000
        Next
        CheckPaths
        CheckFeatures
        CountHits CStr(testCfg)
        idx=idx+1
    Next
    GoConfiguration "Both_Middle"
    Render "Dual_Column_Testbed_V5"
    SaveCurrent "testbed"
    Exit Sub
Failed:
    Note "V5 NATIVE AUDIT ERROR " & Err.Number & " " & Err.Description
End Sub

Private Sub OpenAssembly(ByVal stem As String)
    Dim e As Long,w As Long, active As SldWorks.ModelDoc2
    Set Doc=Sw.OpenDoc6(Root & stem & ".SLDASM",2,1,"",e,w)
    If Doc Is Nothing Then Err.Raise 4101, , "Cannot open " & stem & " (" & e & ")"
    Set active=Sw.ActivateDoc3(Doc.GetTitle,False,2,e)
    If Not active Is Nothing Then Set Doc=active
    Set Assembly=Doc
End Sub

Private Sub GoConfiguration(ByVal nm As String)
    Dim cfg As SldWorks.Configuration
    Doc.ShowConfiguration2 nm
    Set cfg=Doc.ConfigurationManager.ActiveConfiguration
    If cfg.Name<>nm Then Err.Raise 4101, , "Cannot activate " & nm
    Assembly.ResolveAllLightWeightComponents False
End Sub

Private Sub CheckPaths()
    Dim items As Variant, arg As Variant,c As SldWorks.Component2, file As String
    items=Assembly.GetComponents(False)
    If Not IsArray(items) Then Err.Raise 4101, , "No assembly components"
    For Each arg In items
        Set c=arg
        file=c.GetPathName
        If StrComp(Left$(file,Len(Root)),Root,vbTextCompare)<>0 Then Err.Raise 4101, , "External reference " & file
    Next
    Note "NATIVE PATHS V5 ONLY components=" & (UBound(items)-LBound(items)+1)
End Sub

Private Sub CheckFeatures()
    Dim f As SldWorks.Feature, rebuilt As Boolean
    rebuilt=Doc.ForceRebuild3(False)
    Note "NATIVE REBUILD " & rebuilt & " needs=" & Doc.Extension.NeedsRebuild2
    Set f=Doc.FirstFeature
    Do While Not f Is Nothing
        CheckFeature f
        Set f=f.GetNextFeature
    Loop
End Sub

Private Sub CheckFeature(ByVal f As SldWorks.Feature)
    Dim code As Long, warn As Boolean, child As SldWorks.Feature
    code=f.GetErrorCode2(warn)
    If code<>0 Then Note "NATIVE FEATURE " & f.Name & " code=" & code & " warning=" & warn
    Set child=f.GetFirstSubFeature
    Do While Not child Is Nothing
        CheckFeature child
        Set child=child.GetNextSubFeature
    Loop
End Sub

Private Sub SetupMiddle(ByVal mode As String)
    Dim key As Variant,f As SldWorks.Feature, ok As Boolean
    Dim c As SldWorks.Component2, t As SldWorks.MathTransform, values As Variant
    For Each key In Array("Travel_Limit_0_to_600_mm","Height_0","Height_600","Height_300")
        Set f=Assembly.FeatureByName(CStr(key))
        If f Is Nothing Then Err.Raise 4101, , "Missing " & key
        If CStr(key)="Height_300" Then
            ok=f.SetSuppression2(1,1,Empty)
        Else
            ok=f.SetSuppression2(0,1,Empty)
        End If
        Note "NATIVE MODE MATE " & mode & " " & key & " " & ok
    Next
    Doc.ForceRebuild3 False
    Set c=Assembly.GetComponentByName("V5_06_Carrier-1")
    Set t=c.Transform2
    values=t.ArrayData
    Note "NATIVE MODE POSITION " & mode & " z_mm=" & values(11)*1000
    If mode="DualArm_Torso_Mode" Then Render "Dual_Arm_Torso_V5"
End Sub

Private Sub Render(ByVal stem As String)
    Doc.ShowNamedView2 "*Isometric",7
    Doc.ViewZoomtofit2
    If Doc.SaveBMP(Root & "Screenshots\" & stem & ".bmp",2200,1600) Then Note "SCREEN " & stem & " refreshed"
End Sub

Private Sub SaveCurrent(ByVal label As String)
    Dim e As Long,w As Long
    Dim saved As Boolean
    saved=Doc.Save3(1,e,w)
    Note "NATIVE SAVE " & label & " result=" & saved & " e=" & e & " w=" & w
End Sub

Private Sub CheckMotion(ByVal z As Double)
    Dim c As SldWorks.Component2, t As SldWorks.MathTransform,u As SldWorks.MathUtility
    Dim data As Variant, newData(15) As Double, i As Long, solved As Boolean
    Set c=Assembly.GetComponentByName("V5_06_Carrier-1")
    If c Is Nothing Then Err.Raise 4101, , "Missing travel carrier"
    Set t=c.Transform2
    data=t.ArrayData
    For i=0 To 15
        newData(i)=data(i)
    Next
    newData(11)=z
    data=newData
    Set u=Sw.GetMathUtility
    Set t=u.CreateTransform(data)
    Dim drag As SldWorks.DragOperator, added As Boolean, started As Boolean, ended As Boolean
    Set drag=Assembly.GetDragOperator
    added=drag.AddComponent(c,False)
    drag.CollisionDetectionEnabled=False
    drag.DynamicClearanceEnabled=False
    drag.TransformType=0
    drag.DragMode=2
    drag.UseAbsoluteTransform=True
    started=drag.BeginDrag
    If added And started Then solved=drag.Drag(t)
    If started Then ended=drag.EndDrag
    Note "NATIVE DRAG status added=" & added & " begin=" & started & " end=" & ended
    Doc.ForceRebuild3 False
    Set t=c.Transform2
    data=t.ArrayData
    Note "NATIVE MOTION request_mm=" & z*1000 & " actual_mm=" & data(11)*1000 & " solve=" & solved
End Sub

Private Sub CountHits(ByVal name As String)
    Dim manager As SldWorks.InterferenceDetectionMgr, hits As Variant
    Set manager=Assembly.InterferenceDetectionManager
    manager.TreatCoincidenceAsInterference=False
    hits=manager.GetInterferences
    Note "NATIVE INTERFERENCE " & name & " " & manager.GetInterferenceCount
    manager.Done
End Sub

Private Sub Note(ByVal message As String)
    Dim f As Integer
    f=FreeFile
    Open Root & "Audit\SolidWorks_V5_native.txt" For Append As #f
    Print #f,message
    Close #f
End Sub



