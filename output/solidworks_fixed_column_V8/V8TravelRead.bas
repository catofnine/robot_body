Attribute VB_Name = "V8TravelRead"
Option Explicit
Public Sub Main()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks,doc As SldWorks.ModelDoc2,assy As SldWorks.AssemblyDoc
    Dim e As Long,w As Long,cfg As SldWorks.Configuration,f As SldWorks.Feature,spec As Object
    Dim i As Long,c As SldWorks.Component2,t As SldWorks.MathTransform,v As Variant,manager As SldWorks.InterferenceDetectionMgr
    Dim hits As Variant,items As Variant,item As Variant
    Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8\"
    Set sw=Application.SldWorks
    Set doc=sw.OpenDoc6(root & "Dual_Column_BackToBack_V8.SLDASM",2,3,"V8_Interactive_Travel",e,w)
    If doc Is Nothing Then Err.Raise 4101, , "open " & e
    Set assy=doc
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    If cfg.Name<>"V8_Interactive_Travel" Then doc.ShowConfiguration2 "V8_Interactive_Travel"
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    If cfg.Name<>"V8_Interactive_Travel" Then Err.Raise 4101, , "configuration selection"
    assy.ResolveAllLightWeightComponents False
    If doc.ForceRebuild3(False)=False Then Err.Raise 4101, , "rebuild failed"
    For i=0 To 2
        Set f=assy.FeatureByName("V8_Travel_Limit_" & i)
        If f Is Nothing Then Err.Raise 4101, , "missing limit " & i
        Set spec=f.GetDefinition
        Log "REVISED LIMIT " & i & " min/max=" & spec.MinimumDistance*1000 & "/" & spec.MaximumDistance*1000
    Next
    items=assy.GetComponents(True)
    For Each item In items
        Set c=item
        If InStr(1,c.GetPathName,root & "Parts\",vbTextCompare)<>1 Then Err.Raise 4101, , "external reference" & c.GetPathName
        If InStr(c.Name2,"V8_06_Carrier-")=1 Or InStr(c.Name2,"V8_29_Panel_Carriage-")=1 Then
            Set t=c.Transform2
            v=t.ArrayData
            Log "REVISED POSITION V8_Interactive_Travel " & c.Name2 & " z_mm=" & v(11)*1000
        End If
    Next
    Set manager=assy.InterferenceDetectionManager
    manager.TreatCoincidenceAsInterference=False
    hits=manager.GetInterferences
    Log "INTERFERENCE V8_Interactive_Travel " & manager.GetInterferenceCount
    manager.Done
    Log "REVISED TRAVEL READ PASS"
    Exit Sub
Failed:
    Log "FINALIZE ERROR direct Travel test " & Err.Number & " " & Err.Description
End Sub

Private Sub Log(ByVal s As String)
    Dim f As Integer
    f=FreeFile
    Open "E:\research\robot_body\output\solidworks_fixed_column_V8\Audit\SolidWorks_V8_native.txt" For Append As #f
    Print #f,s
    Close #f
End Sub
