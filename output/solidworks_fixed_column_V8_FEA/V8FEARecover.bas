Attribute VB_Name = "V8FEARecover"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private doc As SldWorks.ModelDoc2
Private study As Object
Private result As Object

Public Sub Main()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks, assy As SldWorks.AssemblyDoc, addin As Object, sdk As Object, simDoc As Object, sm As Object
    Dim i As Long, n As Long, names As Variant, filename As String, e As Long, db As String
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    If doc Is Nothing Then Err.Raise 4301, , "Open isolated simulation assembly"
    If StrComp(doc.GetPathName, root & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) <> 0 Then Err.Raise 4301, , "Unexpected assembly location"
    Set assy = doc
    Set addin = sw.GetAddInObject("SldWorks.Simulation")
    Set sdk = addin.CosmosWorks
    Set simDoc = sdk.ActiveDoc
    Set sm = simDoc.StudyManager
    names = Array("FEA_LC1_Side_Reach", "FEA_LC2_Front_Reach", "FEA_LC3_Asym_Twist", "FEA_LC4_Brake_Shock", "FEA_Modal_Highest")
    For i = 0 To UBound(names)
        filename = root & "Results\" & names(i) & "\raw.txt"
        If Len(Dir$(root & "Results\" & names(i) & "\completed_corrected.txt")) > 0 Then
            For n = 0 To sm.StudyCount - 1
                Set study = sm.GetStudy(n)
                If study.Name = names(i) Then Exit For
            Next
            If n < sm.StudyCount Then
                sm.ActiveStudy = n
                db = root & "Results\" & names(i) & "\Dual_Column_BackToBack_V8-" & names(i) & ".CWR"
                If Len(Dir$(db)) > 0 Then
                    db = Left$(db, InStrRev(db, "\"))
                    e = study.ConnectAnalysisDatabase(db)
                    If e = 2 Then e = study.ConnectAnalysisDatabase(Left$(db, Len(db) - 1))
                    Append root & "Audit\CosmosWorks_Studies.txt", "CONNECT " & study.Name & " folder code=" & e
                End If
                Set result = study.Results
                If Not result Is Nothing Then Extract i, assy, filename
            End If
        End If
    Next
    Exit Sub
Failed:
    Append root & "Audit\CosmosWorks_Studies.txt", "POST ERROR " & Err.Number & " " & Err.Description
End Sub

Private Sub Extract(ByVal idx As Long, ByVal assy As SldWorks.AssemblyDoc, ByVal path As String)
    On Error GoTo Failed
    If idx < 4 Then
        ExtractReaction assy, path
        ExtractFOS assy, path, False
        ExtractFOS assy, path, True
    End If
    If idx < 3 Then ExtractOptics assy, path
    Select Case idx
    Case 0
        Plot 2, 9, 3, 0, "FEA_LC1_Stress"
    Case 1
        Plot 2, 9, 3, 0, "FEA_LC2_Stress"
        Plot 1, 3, 0, 0, "FEA_LC2_Displacement"
    Case 2
        Plot 1, 3, 0, 0, "FEA_LC3_Twist_Displacement"
    Case 4
        Plot 1, 3, 0, 1, "FEA_Modal_Mode1"
        Plot 1, 3, 0, 2, "FEA_Modal_Mode2"
    End Select
    Exit Sub
Failed:
    Append root & "Audit\CosmosWorks_Studies.txt", "POST " & study.Name & " error=" & Err.Number & " " & Err.Description
End Sub

Private Sub ExtractReaction(ByVal assy As SldWorks.AssemblyDoc, ByVal path As String)
    On Error GoTo Failed
    Dim a(11) As Variant, sels As Variant, entries As Variant, k As Variant
    Dim i As Long, e As Long, f As SldWorks.Face2, c As SldWorks.Component2
    Dim both As Variant, per As Variant, raw As Variant, s As String
    entries = assy.GetComponents(True)
    For Each k In entries
        Set c = k
        If InStr(c.Name2, "FEA_Annular_Footprint") = 1 And c.GetSuppression <> 0 Then
            Set a(i) = HorizontalFace(c, -0.002)
            i = i + 1
        End If
    Next
    If i <> 12 Then Err.Raise 4301, , "Reaction support count " & i
    sels = a
    raw = result.GetReactionForcesAndMomentsWithSelections(1, Nothing, 0, (sels), both, per, e)
    s = "support_reaction_N,api_error=" & e
    If IsArray(both) Then
        For Each k In both
            s = s & "," & CStr(k)
        Next
    End If
    Append path, s
    Exit Sub
Failed:
    Append root & "Audit\CosmosWorks_Studies.txt", "POST REACTION " & study.Name & " error=" & Err.Number & " " & Err.Description
End Sub

Private Sub ExtractOptics(ByVal assy As SldWorks.AssemblyDoc, ByVal path As String)
    On Error GoTo Failed
    Dim c As SldWorks.Component2, f As SldWorks.Face2, k As Variant, nodes As Variant, mesh As Object
    Dim e As Long, i As Long, j As Long, index As Long, dimIndex As Long, targetX As Double, targetY As Double
    Dim x As Double, y As Double, d As Double, closest As Double, n As Long, nd(4) As Long, val As Variant
    Dim line As String, noReference As Object
    For Each k In assy.GetComponents(True)
        Set c = k
        If InStr(c.Name2, "V8_27_") = 1 And c.GetSuppression <> 0 Then
            Set f = HorizontalFace(c, 1.34)
            Exit For
        End If
    Next
    If f Is Nothing Then Err.Raise 4301, , "Bridge top face missing"
    Set mesh = study.Mesh
    nodes = mesh.GetNodeDataFromEntity(f, e)
    If e <> 0 Or Not IsArray(nodes) Then Err.Raise 4301, , "Bridge nodes code=" & e
    For i = 0 To 4
        targetX = 0#: targetY = 0#
        If i < 4 Then
            targetX = IIf(i Mod 2 = 0, -0.17, 0.17)
            targetY = IIf(i < 2, -0.09, 0.09)
        End If
        closest = 100#
        For j = LBound(nodes) To UBound(nodes) - 3 Step 4
            n = CLng(nodes(j))
            x = CDbl(nodes(j + 1)): y = CDbl(nodes(j + 2))
            If Abs(nodes(j + 3) - 1.34) > 0.0001 Then
                If Abs(nodes(j + 3) - 1340#) < 0.1 Then
                    x = x / 1000#: y = y / 1000#
                Else
                    GoTo NextNode
                End If
            End If
            d = (x - targetX) ^ 2 + (y - targetY) ^ 2
            If d < closest Then
                closest = d
                nd(i) = n
                index = j
            End If
NextNode:
        Next
        If closest > 0.000225 Or nd(i) < 1 Then Err.Raise 4301, , "No near mesh node for bridge probe " & i
        x = nodes(index + 1): y = nodes(index + 2)
        If Abs(nodes(index + 3) - 1.34) < 0.0001 Then
            x = x * 1000#: y = y * 1000#
        End If
        Append path, "optical_node_" & i & ",api_error=0," & nd(i) & "," & x & "," & y & ",1340"
    Next
    For dimIndex = 0 To 2
        line = "optical_mm_component_" & dimIndex & ",api_error=0"
        For i = 0 To 4
            val = result.GetDisplacementComponentForAllStepsAtNode(dimIndex, nd(i), noReference, 0, e)
            If e <> 0 Or Not IsArray(val) Then Err.Raise 4301, , "Nodal displacement code=" & e & " node=" & nd(i)
            line = line & "," & CStr(val(LBound(val)))
        Next
        Append path, line
    Next
    Exit Sub
Failed:
    Append root & "Audit\CosmosWorks_Studies.txt", "POST OPTICS " & study.Name & " error=" & Err.Number & " " & Err.Description
End Sub

Private Function HorizontalFace(ByVal c As SldWorks.Component2, ByVal at As Double) As SldWorks.Face2
    Dim part As SldWorks.PartDoc, b As Variant, k As Variant, bh As SldWorks.Body2, f As SldWorks.Face2
    Dim surf As SldWorks.Surface, box As Variant, best As Double
    Set part = c.GetModelDoc2
    For Each b In part.GetBodies2(0, True)
        Set bh = b
        For Each k In bh.GetFaces
            Set f = k
            Set surf = f.GetSurface
            If surf.IsPlane Then
                box = f.GetBox
                If Abs(box(2) - at) < 0.00005 And Abs(box(5) - at) < 0.00005 And f.GetArea > best Then
                    best = f.GetArea
                    Set HorizontalFace = c.GetCorrespondingEntity(f)
                End If
            End If
        Next
    Next
End Function

Private Sub ExtractFOS(ByVal assy As SldWorks.AssemblyDoc, ByVal path As String, ByVal aluminum As Boolean)
    On Error GoTo Failed
    Dim group As New Collection, item As Variant, c As SldWorks.Component2, isAluminum As Boolean
    Dim found As Variant, b As Variant, info As Variant, bodies() As Variant, i As Long, e As Long, raw As Variant, label As String
    label = IIf(aluminum, "fos_aluminum", "fos_steel")
    For Each item In assy.GetComponents(True)
        Set c = item
        If c.GetSuppression <> 0 And InStr(c.Name2, "V8_") = 1 Then
            isAluminum = InStr(c.Name2, "V8_06_") = 1 Or InStr(c.Name2, "V8_12_") = 1 Or InStr(c.Name2, "V8_28_") = 1 Or InStr(c.Name2, "V8_29_") = 1
            If isAluminum = aluminum Then
                found = c.GetBodies3(0, info)
                If IsArray(found) Then
                    For Each b In found
                        group.Add b
                    Next
                End If
            End If
        End If
    Next
    If group.Count = 0 Then Err.Raise 4301, , "Empty structural body group"
    ReDim bodies(0 To group.Count - 1)
    For i = 1 To group.Count
        Set bodies(i - 1) = group(i)
    Next
    raw = result.GetMinMaxFactorOfSafety(False, (bodies), 0, 3, e)
    If e = 0 And IsArray(raw) Then
        Append path, label & ",api_error=0," & raw(0) & "," & raw(1)
    Else
        Append path, label & ",api_error=" & e
    End If
    Exit Sub
Failed:
    Append root & "Audit\CosmosWorks_Studies.txt", "POST FOS " & label & " error=" & Err.Number & " " & Err.Description
End Sub

Private Sub Plot(ByVal kind As Long, ByVal component As Long, ByVal units As Long, ByVal mode As Long, ByVal name As String)
    On Error GoTo Failed
    Dim p As Object, e As Long
    Set p = result.CreatePlot(kind, component, units, False, e)
    If p Is Nothing Or e <> 0 Then Err.Raise 4301, , "CreatePlot code=" & e
    p.SetPlotTitle name
    If mode > 0 Then
        e = p.SetModeShape(mode)
        If e <> 0 Then Err.Raise 4301, , "mode plot code=" & e
    End If
    doc.ShowNamedView2 "*Isometric", 7
    doc.ViewZoomtofit2
    e = p.ActivatePlot()
    If e <> 0 Then Err.Raise 4301, , "ActivatePlot code=" & e
    doc.GraphicsRedraw2
    If Not doc.SaveBMP(root & "Results\" & name & ".bmp", 1920, 1080) Then Err.Raise 4301, , "bitmap capture"
    Exit Sub
Failed:
    Append root & "Audit\CosmosWorks_Studies.txt", "POST PLOT " & name & " error=" & Err.Number & " " & Err.Description
End Sub

Private Sub Append(ByVal path As String, ByVal data As String)
    Dim f As Integer
    f = FreeFile
    Open path For Append As #f
    Print #f, data
    Close #f
End Sub
