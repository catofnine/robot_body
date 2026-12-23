Attribute VB_Name = "V5ParkTravel"
Option Explicit
Public Sub Main()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks, d As SldWorks.ModelDoc2, a As SldWorks.AssemblyDoc, f As SldWorks.Feature, spec As Object
    Dim c As SldWorks.Component2,t As SldWorks.MathTransform, coords As Variant, util As SldWorks.MathUtility
    Dim start(15) As Double, i As Long, e As Long, w As Long, ok As Boolean
    Set sw=Application.SldWorks
    Set d=sw.OpenDoc6("E:\research\robot_body\output\solidworks_fixed_column_V5\Fixed_Column_V5.SLDASM",2,1,"",e,w)
    Set d=sw.ActivateDoc3(d.GetTitle,False,2,e)
    Set a=d
    d.ShowConfiguration2 "V5_Travel"
    a.EditAssembly
    a.ResolveAllLightWeightComponents False
    Set f=a.FeatureByName("Travel_Limit_0_to_600_mm")
    Set spec=f.GetDefinition
    spec.Distance=0.3
    spec.MinimumDistance=0#
    spec.MaximumDistance=0.6
    ok=f.ModifyDefinition(spec,d,Nothing)
    Log "NATIVE TRAVEL set nominal 300 result=" & ok
    d.ForceRebuild3 False
    Set spec=f.GetDefinition
    Set c=a.GetComponentByName("V5_06_Carrier-1")
    Set t=c.Transform2
    coords=t.ArrayData
    Log "NATIVE TRAVEL readback start=" & spec.Distance*1000 & " position=" & coords(11)*1000 & " min/max=" & spec.MinimumDistance*1000 & "/" & spec.MaximumDistance*1000
    For i=0 To 15
        start(i)=coords(i)
    Next
    start(11)=0.32
    coords=start
    Set util=sw.GetMathUtility
    Set t=util.CreateTransform(coords)
    ok=c.SetTransformAndSolve2(t)
    Set t=c.Transform2
    coords=t.ArrayData
    Log "NATIVE TRAVEL immediate solve target 320 actual=" & coords(11)*1000 & " result=" & ok
    d.ForceRebuild3 False
    Set t=c.Transform2
    coords=t.ArrayData
    Log "NATIVE TRAVEL rebuilt after target 320 actual=" & coords(11)*1000
    If Abs(coords(11)-0.3)>0.00001 Then
        Set spec=f.GetDefinition
        spec.Distance=0.3
        f.ModifyDefinition spec,d,Nothing
        d.ForceRebuild3 False
    End If
    d.ShowConfiguration2 "SingleArm_Mode"
    ok=d.Save3(1,e,w)
    Log "NATIVE TRAVEL save result=" & ok & " e=" & e & " w=" & w
    Exit Sub
Failed:
    Log "NATIVE TRAVEL ERROR " & Err.Number & " " & Err.Description
End Sub

Private Sub Log(ByVal detail As String)
    Dim i As Integer
    i=FreeFile
    Open "E:\research\robot_body\output\solidworks_fixed_column_V5\Audit\SolidWorks_V5_native.txt" For Append As #i
    Print #i,detail
    Close #i
End Sub
