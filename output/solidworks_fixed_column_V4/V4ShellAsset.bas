Attribute VB_Name = "V4ShellAsset"
Option Explicit
Private Const root As String = "E:\research\robot_body\"
Public Sub ImportAudit()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks, d As SldWorks.ModelDoc2, p As SldWorks.PartDoc
    Dim b As SldWorks.Body2, mode As Object, data As Variant, v As Variant, shape As Variant
    Dim a As Double, y As Double, z As Double, low(2) As Double, high(2) As Double
    Dim i As Long, count As Long, errorCode As Long, warnings As Long, logId As Integer
    Dim oldSetting As Boolean, restore As Boolean, volume As Double, ok As Boolean, path As String
    Set sw=Application.SldWorks
    logId=FreeFile
    Open root & "vendor_step\torso_exact_audit.txt" For Append As #logId
    Print #logId, "BEGIN import exact audit " & Now
    Close #logId
    oldSetting=sw.GetUserPreferenceToggle(691)
    restore=True
    sw.SetUserPreferenceToggle 691,False
    Set mode=sw.GetImportFileData(root & "vendor_step\torso_shell.step")
    Set d=sw.LoadFile4(root & "vendor_step\torso_shell.step","r",mode,errorCode)
    sw.SetUserPreferenceToggle 691,oldSetting
    restore=False
    Open root & "vendor_step\torso_exact_audit.txt" For Append As #logId
    If d Is Nothing Then Err.Raise 4101,,"STEP import returned no document, code " & errorCode
    If d.GetType<>1 Then Err.Raise 4102,,"STEP import was not a part"
    Set p=d
    shape=p.GetBodies2(0,False)
    If Not IsArray(shape) Then Err.Raise 4103,,"No solid bodies in STEP import"
    For i=0 To 2
        low(i)=1E+20
        high(i)=-1E+20
    Next
    For Each v In shape
        Set b=v
        For i=0 To 2
            b.GetExtremePoint -CDbl(i=0)*-1,-CDbl(i=1)*-1,-CDbl(i=2)*-1,a,y,z
            Select Case i
            Case 0: If a<low(i) Then low(i)=a
            Case 1: If y<low(i) Then low(i)=y
            Case 2: If z<low(i) Then low(i)=z
            End Select
            b.GetExtremePoint -CDbl(i=0),-CDbl(i=1),-CDbl(i=2),a,y,z
            Select Case i
            Case 0: If a>high(i) Then high(i)=a
            Case 1: If y>high(i) Then high(i)=y
            Case 2: If z>high(i) Then high(i)=z
            End Select
        Next
        data=b.GetMassProperties(1#)
        volume=volume+data(3)
        count=count+1
        Print #logId,"body=" & b.Name
    Next
    For i=0 To 2
        Print #logId,"axis=" & i & " min_mm=" & low(i)*1000 & " max_mm=" & high(i)*1000 & " size_mm=" & (high(i)-low(i))*1000
    Next
    Print #logId,"solids=" & count & " volume_mm3=" & volume*1000000000#
    Print #logId,"force_rebuild=" & d.ForceRebuild3(False) & " needs_rebuild=" & d.Extension.NeedsRebuild2
    path=root & "output\solidworks_fixed_column_V4\Parts\V4_22_Torso_Shell.SLDPRT"
    If Dir$(path)<>"" Then Err.Raise 4104,,"Native shell exists; avoid overwrite"
    ok=d.Extension.SaveAs(path,0,1,Nothing,errorCode,warnings)
    If Not ok Or errorCode<>0 Then Err.Raise 4105,,"Could not save shell " & errorCode
    Print #logId,"SAVED native " & path
    Close #logId
    Exit Sub
Failed:
    Dim note As String
    note="IMPORT ERROR " & Err.Number & " " & Err.Description
    On Error Resume Next
    If restore Then sw.SetUserPreferenceToggle 691,oldSetting
    Close #logId
    If logId<1 Then logId=FreeFile
    Open root & "vendor_step\torso_exact_audit.txt" For Append As #logId
    Print #logId,note
    Close #logId
End Sub
