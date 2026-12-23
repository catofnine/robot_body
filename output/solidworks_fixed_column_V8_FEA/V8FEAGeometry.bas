Attribute VB_Name = "V8FEAGeometry"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc

Public Sub Main()
    On Error GoTo Failed
    Dim oldT As String, oldB As Boolean,restore As Boolean
    Dim e As Long,w As Long,i As Long,j As Long,grp As Variant,k As Variant,side As Variant,g As Variant
    Dim cfg As SldWorks.Configuration,c As SldWorks.Component2,rows As Variant,s As String,items As Variant
    Dim survivors As Variant,p As Variant,ok As Boolean,count As Long, suffix As String
    Set sw=Application.SldWorks
    Set doc=sw.ActiveDoc
    Must Not doc Is Nothing,"no active clone"
    Must StrComp(doc.GetPathName,root & "Dual_Column_BackToBack_V8.SLDASM",vbTextCompare)=0,"activate isolated clone"
    Set assy=doc
    items=assy.GetComponents(True)
    For Each k In items
        Set c=k
        Must InStr(1,c.GetPathName,root & "Parts\",vbTextCompare)=1,"unsafe component " & c.GetPathName
    Next
    oldT=sw.GetUserPreferenceStringValue(8)
    oldB=sw.GetUserPreferenceToggle(111)
    restore=True
    sw.SetUserPreferenceStringValue 8,"C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_part.prtdot"
    sw.SetUserPreferenceToggle 111,True
    For Each k In Array("FEA_Annular_Footprint","FEA_Rigid_Slide_Link","FEA_Panel_Link")
        ImportPart CStr(k)
    Next
    sw.SetUserPreferenceStringValue 8,oldT
    sw.SetUserPreferenceToggle 111,oldB
    restore=False
    Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy=doc
    doc.ShowConfiguration2 "V8_Arms_Highest_Panel_Top"
    Set cfg=doc.GetConfigurationByName("V8_FEA_Idealized")
    Must cfg Is Nothing,"idealized config already exists"
    Set cfg=doc.ConfigurationManager.AddConfiguration2("V8_FEA_Idealized","Approved idealized upper-stiffness model","",0,"V8_Arms_Highest_Panel_Top","",True)
    Must Not cfg Is Nothing,"cannot create derived simulation configuration"
    Activate "V8_FEA_Idealized"
    survivors=Array("V8_01_","V8_02_","V8_06_","V8_12_","V8_13_","V8_15_","V8_25_","V8_26_","V8_27_","V8_28_","V8_29_","V8_31_Root","V8_32_")
    items=assy.GetComponents(True)
    For Each k In items
        Set c=k
        s=c.Name2
        ok=False
        For Each p In survivors
            If InStr(s,CStr(p))=1 Then ok=True
        Next
        If Not ok Then
            e=c.SetSuppression2(0)
            Must c.GetSuppression=0,"cannot suppress " & s & " code=" & e
        Else
            count=count+1
        End If
    Next
    rows=Array(Array(-205,-128,-43,43,128,205),Array(-90,-58,-22,22,58,90))
    For i=0 To 1
        grp=rows(i)
        For Each k In grp
            InsertFixed "FEA_Annular_Footprint",CDbl(k)/1000,IIf(i=0,-0.14,0.142),0#
        Next
    Next
    For Each side In Array(-1,1)
        For Each g In Array(-55,55)
            For Each k In Array(835,1135)
                InsertFixed "FEA_Rigid_Slide_Link",IIf(side<0,-0.222,0.192),CDbl(g-8)/1000,CDbl(k-16)/1000
            Next
        Next
    Next
    InsertFixed "FEA_Panel_Link",-0.108,0.095,1.1275
    InsertFixed "FEA_Panel_Link",0.092,0.095,1.1275
    Must doc.ForceRebuild3(False),"idealized rebuild failed"
    Note "IDEALIZED CORE INSTANCES " & count
    RecordPose
    Must doc.Save3(1,e,w),"save idealized clone " & e
    Note "IDEALIZED SAVED e=" & e
    Set cfg=doc.ConfigurationManager.AddConfiguration2("V8_FEA_BrakeOnly","Clamp loads directly on mounting strips","",0,"V8_FEA_Idealized","",True)
    Must Not cfg Is Nothing,"create clamp load configuration"
    Activate "V8_FEA_BrakeOnly"
    items=assy.GetComponents(True)
    For Each k In items
        Set c=k
        s=c.Name2
        If InStr(s,"V8_06_")=1 Or InStr(s,"V8_12_")=1 Or InStr(s,"FEA_Rigid_Slide_Link")=1 Then
            e=c.SetSuppression2(0)
            Must c.GetSuppression=0,"LC4 removal " & s
        End If
    Next
    Must doc.ForceRebuild3(False),"LC4 rebuild failed"
    Must doc.Save3(1,e,w),"save LC4 configuration"
    Activate "V8_FEA_Idealized"
    Note "BRAKE ONLY SAVED"
    Exit Sub
Failed:
    Note "GEOMETRY ERROR " & Err.Number & " " & Err.Description
    If restore Then
        sw.SetUserPreferenceStringValue 8,oldT
        sw.SetUserPreferenceToggle 111,oldB
    End If
End Sub

Private Sub ImportPart(ByVal stem As String)
    Dim p As SldWorks.ModelDoc2,active As SldWorks.ModelDoc2,opts As Object,e As Long,w As Long
    Dim dest As String,prior As Boolean
    dest=root & "Parts\" & stem & ".SLDPRT"
    If Len(Dir$(dest))>0 Then Exit Sub
    prior=sw.GetUserPreferenceToggle(691)
    sw.SetUserPreferenceToggle 691,False
    Set opts=sw.GetImportFileData(root & "Parts\" & stem & ".step")
    Set p=sw.LoadFile4(root & "Parts\" & stem & ".step","r",opts,e)
    sw.SetUserPreferenceToggle 691,prior
    Must Not p Is Nothing,"STEP import failed " & stem
    Set active=sw.ActivateDoc3(p.GetTitle,False,2,e)
    If Not active Is Nothing Then Set p=active
    Must p.Extension.SaveAs(dest,0,1,Nothing,e,w),"cannot save " & stem
    sw.CloseDoc p.GetTitle
End Sub

Private Sub InsertFixed(ByVal stem As String,ByVal x As Double,ByVal y As Double,ByVal z As Double)
    Dim f(0) As String,cs(0) As String,t(15) As Double,files As Variant,systems As Variant,data As Variant,ret As Variant
    Dim c As SldWorks.Component2
    f(0)=root & "Parts\" & stem & ".SLDPRT"
    t(0)=1: t(4)=1: t(8)=1: t(9)=x: t(10)=y: t(11)=z: t(12)=1
    files=f: systems=cs: data=t
    ret=assy.AddComponents3((files),(data),(systems))
    Must IsArray(ret),"insert " & stem
    Set c=ret(LBound(ret))
    doc.ClearSelection2 True
    Must doc.Extension.SelectByID2(c.GetSelectByIDString,"COMPONENT",0,0,0,False,0,Nothing,0),"select " & stem
    assy.FixComponent
    doc.ClearSelection2 True
    Dim state As Long
    state=c.SetSuppression2(2)
End Sub

Private Sub RecordPose()
    Dim c As SldWorks.Component2,k As Variant,items As Variant,t As SldWorks.MathTransform,a As Variant
    items=assy.GetComponents(True)
    For Each k In items
        Set c=k
        If InStr(c.Name2,"V8_06_")=1 Or InStr(c.Name2,"V8_29_")=1 Then
            Set t=c.Transform2
            a=t.ArrayData
            Note "IDEALIZED POSE " & c.Name2 & " z_mm=" & a(11)*1000
        End If
    Next
End Sub

Private Sub Activate(ByVal name As String)
    Dim cfg As SldWorks.Configuration
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    If cfg.Name<>name Then doc.ShowConfiguration2 name
    Set cfg=doc.ConfigurationManager.ActiveConfiguration
    Must cfg.Name=name,"configuration " & name
    assy.ResolveAllLightWeightComponents False
End Sub

Private Sub Must(ByVal x As Boolean,ByVal reason As String)
    If x=False Then Err.Raise 4101,,reason
End Sub

Private Sub Note(ByVal s As String)
    Dim f As Integer
    f=FreeFile
    Open root & "Audit\CosmosWorks_Preflight.txt" For Append As #f
    Print #f,s
    Close #f
End Sub
