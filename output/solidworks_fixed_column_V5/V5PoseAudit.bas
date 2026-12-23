Attribute VB_Name = "V5PoseAudit"
Option Explicit
Public Sub Main()
On Error GoTo Failed
Dim sw As SldWorks.SldWorks,d As SldWorks.ModelDoc2,a As SldWorks.AssemblyDoc,c As SldWorks.Component2
Dim conf As Variant, key As Variant,f As SldWorks.Feature
Dim x As Variant,t As SldWorks.MathTransform,st As Variant,e As Long,w As Long
Set sw=Application.SldWorks
Set d=sw.OpenDoc6("E:\research\robot_body\output\solidworks_fixed_column_V5\Fixed_Column_V5.SLDASM",2,1,"",e,w)
Set d=sw.ActivateDoc3(d.GetTitle,False,2,e)
Set a=d
For Each conf In Array("V5_Lowest","V5_Middle","V5_Highest","V5_Travel","SingleArm_Mode","DualArm_Torso_Mode")
    d.ShowConfiguration2 CStr(conf)
    a.ResolveAllLightWeightComponents False
    For Each key In Array("V5_06_Carrier","V5_07_Block_Lower_Left","V5_12_Torso_Interface","V5_XI1305_Single","V5_XI1305_DualLeft")
        Set c=a.GetComponentByName(CStr(key) & "-1")
        Set t=c.Transform2
        x=t.ArrayData
        Set f=a.FeatureByName("Lock_" & key)
        If Not f Is Nothing Then
            st=f.IsSuppressed2(1,Empty)
            If IsArray(st) Then Log "POSE LOCK " & conf & " " & key & " suppressed=" & st(LBound(st))
        End If
        Log "POSE " & conf & " " & key & " state=" & c.GetSuppression & " xyz=" & x(9)*1000 & "," & x(10)*1000 & "," & x(11)*1000
    Next
Next
Exit Sub
Failed:
Log "POSE ERROR " & Err.Number & " " & Err.Description
End Sub
Private Sub Log(ByVal s As String)
Dim f As Integer
f=FreeFile
Open "E:\research\robot_body\output\solidworks_fixed_column_V5\Audit\SolidWorks_V5_native.txt" For Append As #f
Print #f,s
Close #f
End Sub
