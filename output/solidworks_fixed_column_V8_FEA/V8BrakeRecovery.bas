Attribute VB_Name = "V8BrakeRecovery"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private Const label As String = "FEA_LC4_Brake_Shock"

Public Sub Main()
    On Error GoTo Failed
    Dim sw As Object, doc As Object, addon As Object, cosmos As Object, ad As Object, mgr As Object
    Dim s As Object, mesh As Object, lbc As Object, l As Object, dirName As String
    Dim i As Long, e As Long, c As Long, o As Long
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    If StrComp(doc.GetPathName, root & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) <> 0 Then Err.Raise 4390, , "open isolated simulation clone"
    Set addon = sw.GetAddInObject("SldWorks.Simulation")
    If addon Is Nothing Then
        e = sw.LoadAddIn("E:\sw\SOLIDWORKS\Simulation\cosworks.dll")
        Set addon = sw.GetAddInObject("SldWorks.Simulation")
    End If
    Set cosmos = addon.CosmosWorks
    Set ad = cosmos.ActiveDoc
    Set mgr = ad.StudyManager
    For i = 0 To mgr.StudyCount - 1
        Set s = mgr.GetStudy(i)
        If s.Name = label Then Exit For
    Next
    If i = mgr.StudyCount Then Err.Raise 4390, , "LC4 missing"
    mgr.ActiveStudy = i
    s.ActivateConfiguration
    If s.ConfigurationName <> "V8_FEA_BrakeOnly" Then Err.Raise 4390, , "unexpected config"
    s.ContactManager.GetGlobalContact c, o
    If c <> 1 Then Err.Raise 4390, , "expected bonded contact"
    Set lbc = s.LoadsAndRestraintsManager
    If lbc.Count <> 10 And lbc.Count <> 9 Then Err.Raise 4390, , "unexpected LC4 condition count " & lbc.Count
    dirName = root & "Results\" & label & "\Recovery"
    If Len(Dir$(dirName, vbDirectory)) = 0 Then MkDir dirName
    s.StaticStudyOptions.ResultFolder = dirName
    Set mesh = s.Mesh
    mesh.MesherType = 1
    mesh.Quality = 1
    mesh.Unit = 0
    e = s.CreateMesh(0, 12#, 8#)
    Log "MESH code=" & e & " nodes=" & mesh.NodeCount & " elements=" & mesh.ElementCount
    If e <> 0 Then Exit Sub
    e = s.RunAnalysis()
    Log "SOLVER code=" & e
    Exit Sub
Failed:
    Log "ERROR " & Err.Number & " " & Err.Description
End Sub

Private Sub Log(ByVal ln As String)
    Dim f As Integer
    f = FreeFile
    Open root & "Audit\Brake_Recovery.txt" For Append As #f
    Print #f, Format$(Now, "yyyy-mm-dd hh:nn:ss") & " " & ln
    Close #f
End Sub
