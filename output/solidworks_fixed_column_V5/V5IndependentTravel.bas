Attribute VB_Name = "V5IndependentTravel"
Option Explicit
Private Const Root As String = "E:\research\robot_body\output\solidworks_fixed_column_V5\"
Private Sw As SldWorks.SldWorks
Private Doc As SldWorks.ModelDoc2
Private Assembly As SldWorks.AssemblyDoc

Public Sub Main()
    On Error GoTo Failed
    Dim req As Variant,c As SldWorks.Component2,block As SldWorks.Component2
    Dim u As SldWorks.MathUtility,t As SldWorks.MathTransform, bt As SldWorks.MathTransform
    Dim v As Variant, b As Variant, m(15) As Double, i As Long, e As Long,w As Long,ok As Boolean
    Set Sw=Application.SldWorks
    Set Doc=Sw.OpenDoc6(Root & "Audit\Travel_Probe_V5.SLDASM",2,3,"V5_Travel",e,w)
    If Doc Is Nothing Then Err.Raise 4101, , "Cannot open V5 travel probe " & e
    Set Doc=Sw.ActivateDoc3(Doc.GetTitle,False,2,e)
    Set Assembly=Doc
    GoConfiguration "V5_Travel"
    Assembly.EditAssembly
    Set u=Sw.GetMathUtility
    Set c=Assembly.GetComponentByName("V5_06_Carrier-1")
    Set block=Assembly.GetComponentByName("V5_07_Block_Lower_Left-1")
    For Each req In Array(0.31,0.1,-0.01,0.3,0.55,0.61)
        Set t=c.Transform2
        v=t.ArrayData
        For i=0 To 15
            m(i)=v(i)
        Next
        m(11)=CDbl(req)
        v=m
        Set t=u.CreateTransform(v)
        ok=c.SetTransformAndSolve2(t)
        Set t=c.Transform2
        v=t.ArrayData
        Set bt=block.Transform2
        b=bt.ArrayData
        Note "TRAVEL PROBE target=" & req*1000 & " carrier=" & v(11)*1000 & " block_delta=" & (b(11)-v(11))*1000 & " result=" & ok
    Next
    Sw.CloseDoc Doc.GetTitle
    Exit Sub
Failed:
    Note "TRAVEL PROBE ERROR " & Err.Number & " " & Err.Description
    If Not Doc Is Nothing Then Sw.CloseDoc Doc.GetTitle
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
    solved=c.SetTransformAndSolve2(t)
    Doc.ForceRebuild3 False
    Set t=c.Transform2
    data=t.ArrayData
    Note "NATIVE SOLVE WITH ACTIVE LIMIT request_mm=" & z*1000 & " actual_mm=" & data(11)*1000 & " solve=" & solved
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






