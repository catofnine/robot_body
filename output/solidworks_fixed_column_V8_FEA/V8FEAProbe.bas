Attribute VB_Name = "V8FEAProbe"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private Const original As String = "E:\research\robot_body\output\solidworks_fixed_column_V8\"
Private Const assemblyName As String = "Dual_Column_BackToBack_V8.SLDASM"

Public Sub Main()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks, d As SldWorks.ModelDoc2, assy As SldWorks.AssemblyDoc
    Dim c As SldWorks.Component2, f As SldWorks.Configuration, item As Variant, bodies As Variant
    Dim parent As String, e As Long, w As Long, fh As Integer, rel As String, deps As Variant
    Dim i As Long,relinked As Long, count As Long, path As String, stage As String
    Set sw=Application.SldWorks
    Note "REVISION " & sw.RevisionNumber
    parent=root & assemblyName
    stage="simulation callback precheck"
    Probe sw
    stage="reference redirect"
    deps=sw.GetDocumentDependencies2(parent,False,False,False)
    If Not IsArray(deps) Then Err.Raise 4101, , "cannot enumerate closed assembly references"
    For i=LBound(deps) To UBound(deps)
        path=CStr(deps(i))
        If InStr(1,path,original & "Parts\",vbTextCompare)=1 Then
            rel=Mid$(path,Len(original)+1)
            If sw.ReplaceReferencedDocument(parent,path,root & rel) Then
                Note "REBIND OK " & rel
            Else
                Note "REBIND FALSE " & rel
            End If
            relinked=relinked+1
        End If
    Next
    Note "REFERENCES REBOUND " & relinked
    deps=sw.GetDocumentDependencies2(parent,False,False,False)
    For i=LBound(deps) To UBound(deps)
        path=CStr(deps(i))
        If InStr(path,":\")=2 Then
            If InStr(1,path,root & "Parts\",vbTextCompare)<>1 Then Err.Raise 4101, , "unsafe reference " & path
        End If
    Next
    stage="open cloned assembly"
    Set d=sw.OpenDoc6(parent,2,1,"V8_Arms_Highest_Panel_Top",e,w)
    If d Is Nothing Then Err.Raise 4101, , "cloned assembly open " & e
    Set assy=d
    assy.ResolveAllLightWeightComponents False
    Set f=d.ConfigurationManager.ActiveConfiguration
    If f.Name<>"V8_Arms_Highest_Panel_Top" Then d.ShowConfiguration2 "V8_Arms_Highest_Panel_Top"
    Set f=d.ConfigurationManager.ActiveConfiguration
    Note "SOURCE CONFIG " & f.Name
    bodies=assy.GetComponents(True)
    For Each item In bodies
        Set c=item
        path=c.GetPathName
        If InStr(1,path,root & "Parts\",vbTextCompare)<>1 Then Err.Raise 4101, , "unsafe resolved component " & path
        count=count+1
        If InStr(c.Name2,"V8_06_Carrier-")=1 Then
            Dim t As SldWorks.MathTransform, a As Variant
            Set t=c.Transform2
            a=t.ArrayData
            Note "CARRIER " & c.Name2 & " z_mm=" & a(11)*1000
        End If
    Next
    Note "NATIVE CLONE REFS " & count
    stage="simulation availability"
    Probe sw
    Exit Sub
Failed:
    Note "PREFLIGHT ERROR " & stage & " " & Err.Number & " " & Err.Description
End Sub

Private Sub Probe(ByVal sw As SldWorks.SldWorks)
    Dim addon As Object, cosmos As Object, active As Object, studies As Object,code As Long
    On Error Resume Next
    Set addon=sw.GetAddInObject("SldWorks.Simulation")
    If addon Is Nothing Then
        code=sw.LoadAddIn("E:\sw\SOLIDWORKS\Simulation\cosworks.dll")
        Note "LOAD ADDIN " & code & " err=" & Err.Number & " " & Err.Description
        Err.Clear
        Set addon=sw.GetAddInObject("CosmosWorks.CosmosWorks")
    End If
    If addon Is Nothing Then
        Note "SIMULATION CALLBACK UNAVAILABLE " & Err.Number & " " & Err.Description
        Exit Sub
    End If
    Set cosmos=addon.CosmosWorks
    If cosmos Is Nothing Then
        Note "COSMOSWORKS UNAVAILABLE " & Err.Number & " " & Err.Description
        Exit Sub
    End If
    Set active=cosmos.ActiveDoc
    If active Is Nothing Then
        Note "COSMOSWORKS ACTIVE DOCUMENT UNAVAILABLE " & Err.Number & " " & Err.Description
        Exit Sub
    End If
    Set studies=active.StudyManager
    If studies Is Nothing Then
        Note "COSMOSWORKS STUDY MANAGER UNAVAILABLE " & Err.Number & " " & Err.Description
    Else
        Note "COSMOSWORKS READY existing studies=" & studies.StudyCount
    End If
End Sub

Private Sub Note(ByVal line As String)
    Dim f As Integer
    f=FreeFile
    Open root & "Audit\CosmosWorks_Preflight.txt" For Append As #f
    Print #f,line
    Close #f
End Sub

