Attribute VB_Name = "V8FEAFinal"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\"
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc
Private manager As Object
Private study As Object
Private loads As Object
Private activeCase As Long
Private phase As String
Private fixturesOnly As Boolean

Public Sub Main()
    ExecuteCase 1, False
End Sub

Public Sub SaveUnloadedStudies()
    Dim i As Long
    fixturesOnly = True
    For i = 2 To 5
        ExecuteCase i, False
    Next
    fixturesOnly = False
End Sub

Public Sub Setup2()
    ExecuteCase 2, False
End Sub

Public Sub Setup3()
    ExecuteCase 3, False
End Sub

Public Sub Setup4()
    ExecuteCase 4, False
End Sub

Public Sub SetupModal()
    ExecuteCase 5, False
End Sub

Public Sub Solve()
    Dim i As Long
    For i = 1 To 5
        ExecuteCase i, True
    Next
End Sub

Public Sub FirstSolve()
    ExecuteCase 1, True
End Sub

Public Sub SolveBrake()
    ExecuteCase 4, False
    ExecuteCase 4, True
End Sub

Public Sub CorrectStatic()
    Dim i As Long
    For i = 1 To 3
        ReviseGravity i
    Next
End Sub

Public Sub SolveSecond()
    ExecuteCase 2, True
End Sub

Public Sub SolveThird()
    ExecuteCase 3, True
End Sub

Public Sub SolveModal()
    ExecuteCase 5, True
End Sub

Private Sub ReviseGravity(ByVal id As Long)
    On Error GoTo Failed
    Dim addin As Object, cosmos As Object, simDoc As Object, entry As Object
    Dim e As Long, w As Long, i As Long, label As String, found As Boolean, saveOk As Boolean
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    Check StrComp(doc.GetPathName, root & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) = 0, "Not the isolated clone"
    activeCase = id
    Set assy = doc
    Set addin = sw.GetAddInObject("SldWorks.Simulation")
    If addin Is Nothing Then
        e = sw.LoadAddIn("E:\sw\SOLIDWORKS\Simulation\cosworks.dll")
        Set addin = sw.GetAddInObject("SldWorks.Simulation")
    End If
    Set cosmos = addin.CosmosWorks
    Set simDoc = cosmos.ActiveDoc
    Set manager = simDoc.StudyManager
    label = Choose(id, "FEA_LC1_Side_Reach", "FEA_LC2_Front_Reach", "FEA_LC3_Asym_Twist")
    For i = 0 To manager.StudyCount - 1
        Set study = manager.GetStudy(i)
        If study.Name = label Then Exit For
    Next
    Check i < manager.StudyCount, "Study not available " & label
    manager.ActiveStudy = i
    Set loads = study.LoadsAndRestraintsManager
    For i = 0 To loads.Count - 1
        Set entry = loads.GetLoadsAndRestraints(i, e)
        If entry.Type = 4 Then
            loads.DeleteLoadsAndRestraints entry.Name
            ApplyGravity FaceAt(Instance("V8_27_", 0), 2, 1.34)
            found = True
            Exit For
        End If
    Next
    Check found, "Gravity feature missing"
    saveOk = doc.Save3(1, e, w)
    Check e = 0, "Gravity save " & e
    Log "GRAVITY CORRECTED " & label & " save=" & saveOk
    WriteLine root & "Results\" & label & "\gravity_corrected.txt", label & " revised"
    Exit Sub
Failed:
    Log "ERROR case=" & id & " stage=gravity direction verification number=" & Err.Number & " " & Err.Description
End Sub

Private Sub ExecuteCase(ByVal id As Long, ByVal solveOnly As Boolean)
    On Error GoTo Failed
    Dim cfg As String, label As String, e As Long, w As Long
    Dim addin As Object, cosmos As Object, simDoc As Object, opts As Object
    Dim c As SldWorks.Component2, face As SldWorks.Face2, k As Variant, cs As Variant
    Dim support(11) As Variant, feet As Variant, noReference As Object
    Dim n As Long, t As Long, opt As Long, s As Long, mateKind As Long
    Dim fLeft As SldWorks.Face2, fRight As SldWorks.Face2, zRef As SldWorks.Face2
    activeCase = id
    label = Choose(id, "FEA_LC1_Side_Reach", "FEA_LC2_Front_Reach", "FEA_LC3_Asym_Twist", "FEA_LC4_Brake_Shock", "FEA_Modal_Highest")
    cfg = IIf(id = 4, "V8_FEA_BrakeOnly", "V8_FEA_Idealized")
    phase = "activate " & cfg
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    Check Not doc Is Nothing, "activate isolated clone"
    Check StrComp(doc.GetPathName, root & "Dual_Column_BackToBack_V8.SLDASM", vbTextCompare) = 0, "unexpected CAD path"
    Set assy = doc
    If doc.ConfigurationManager.ActiveConfiguration.Name <> cfg Then doc.ShowConfiguration2 cfg
    Check doc.ConfigurationManager.ActiveConfiguration.Name = cfg, "configuration failed"
    cs = assy.GetComponents(True)
    For Each k In cs
        Set c = k
        Check InStr(1, c.GetPathName, root & "Parts\", vbTextCompare) = 1, "external component " & c.GetPathName
    Next
    Set addin = sw.GetAddInObject("SldWorks.Simulation")
    If addin Is Nothing Then
        e = sw.LoadAddIn("E:\sw\SOLIDWORKS\Simulation\cosworks.dll")
        Set addin = sw.GetAddInObject("SldWorks.Simulation")
    End If
    Check Not addin Is Nothing, "Simulation add-in not available"
    Set cosmos = addin.CosmosWorks
    Set simDoc = cosmos.ActiveDoc
    Set manager = simDoc.StudyManager
    phase = "study " & label
    Set study = Nothing
    For n = 0 To manager.StudyCount - 1
        Set study = manager.GetStudy(n)
        If study.Name = label Then Exit For
        Set study = Nothing
    Next
    If solveOnly Then
        If Exists(root & "Results\" & label & "\completed_corrected.txt") Then Exit Sub
        Check Exists(root & "Results\" & label & "\ready.txt"), "setup incomplete; solve skipped"
        If id < 4 Then Check Exists(root & "Results\" & label & "\gravity_corrected.txt"), "gravity direction correction required"
        Check Not study Is Nothing, "study missing"
        manager.ActiveStudy = n
        RunAndRead label
        Exit Sub
    End If
    If Exists(root & "Results\" & label & "\ready.txt") Then Exit Sub
    If Not study Is Nothing Then
        manager.DeleteStudy label
    End If
    If id = 5 Then t = 1
    Set study = manager.CreateNewStudy3(label, t, 0, e)
    Check Not study Is Nothing And e = 0, "CreateNewStudy3 code=" & e
    manager.ActiveStudy = manager.StudyCount - 1
    Check study.ConfigurationName = cfg, "wrong study configuration " & study.ConfigurationName
    If Not Exists(root & "Results\" & label) Then
        If Len(Dir$(root & "Results\" & label, vbDirectory)) = 0 Then MkDir root & "Results\" & label
    End If
    If id = 5 Then
        Set opts = study.FrequencyStudyOptions
        opts.Options = 0
        opts.NoOfFrequencies = 6
        Check opts.NoOfFrequencies = 6, "modal mode count"
    Else
        Set opts = study.StaticStudyOptions
        opts.UseSoftSpring2 = False
        opts.UseInertialRelief2 = False
    End If
    opts.ResultFolder = root & "Results\" & label
    Log "STUDY CREATED " & label & " config=" & cfg
    phase = "bonded interaction"
    mateKind = IIf(id = 5, 0, 1)
    study.ContactManager.SetGlobalContact mateKind, 1
    study.ContactManager.GetGlobalContact t, opt
    Check t = mateKind, "not bonded"
    Log "CONTACT type=" & t & " option=" & opt
    phase = "material assign and readback"
    SetMaterials
    Set loads = study.LoadsAndRestraintsManager
    phase = "support zones"
    n = 0
    For Each k In cs
        Set c = k
        If InStr(c.Name2, "FEA_Annular_Footprint") = 1 And c.GetSuppression <> 0 Then
            Set support(n) = FaceAt(c, 2, -0.002)
            n = n + 1
        End If
    Next
    Check n = 12, "support face count=" & n
    feet = support
    Dim fixed As Object
    Set fixed = loads.AddRestraint(0, (feet), noReference, e)
    Check Not fixed Is Nothing And e = 0, "fixed geometry error=" & e
    Log "FIXED support_faces=" & n
    Dim saveOk As Boolean
    saveOk = doc.Save3(1, e, w)
    Check e = 0, "save checkpoint error=" & e
    Log "CHECKPOINT " & label & " materials, global interaction and fixtures; save return=" & saveOk & " errors=" & e & " warnings=" & w
    If fixturesOnly Then Exit Sub
    phase = "permanent remote masses"
    Set c = Instance("V8_27_", 0)
    Set face = FaceAt(c, 2, 1.34)
    Set zRef = face
    Mass face, 5#, 0#, -0.02, 1.46
    Set face = FaceAt(Instance("V8_32_", -1), 2, 0.065)
    Mass face, 2.8, -0.188, 0.132, 0.14
    Set face = FaceAt(Instance("V8_32_", 1), 2, 0.065)
    Mass face, 2.8, 0.188, 0.132, 0.14
    Set face = PanelFace(Instance("V8_29_", 0))
    Mass face, 2.5, 0#, 0.145, 1.15
    phase = "gravity"
    If id < 5 Then ApplyGravity zRef
    phase = "case loads"
    If id = 4 Then
        For s = -1 To 1 Step 2
            Set c = Instance("V8_02_", s)
            For n = -1 To 1 Step 2
                Set face = StripFace(c, n)
                Wrench face, s * 0.192, n * 0.055, 0.98, 0#, 0#, -372.78, 0#, s * 75#, 0#
            Next
        Next
    Else
        For s = -1 To 1 Step 2
            Set face = FaceAt(Instance("V8_12_", s), 1, -0.182)
            Select Case id
            Case 1
                Mass face, 15.25, s * 0.582, 0#, 0.98
                Mass face, 8.13, s * 0.982, 0#, 0.98
            Case 2
                Mass face, 12.2, s * 0.32, -0.32, 0.98
                Mass face, 6.5, s * 0.32, -0.72, 0.98
            Case 3
                Mass face, 12.2, s * 0.32, s * 0.32, 0.98
                Mass face, 6.5, s * 0.32, IIf(s < 0, -0.72, 0.45), 0.98
                Wrench face, s * 0.32, IIf(s < 0, -0.72, 0.45), 0.98, 0#, s * 50#, 0#, 0#, 0#, 0#
            Case 5
                Mass face, 18.7, s * 0.48, -0.18, 1.02
            End Select
        Next
    End If
    phase = "save studies"
    saveOk = doc.Save3(1, e, w)
    Check e = 0, "save error=" & e
    Log "SETUP SAVE return=" & saveOk & " warnings=" & w
    WriteLine root & "Results\" & label & "\ready.txt", label & " setup complete"
    Log "STUDY READY " & label
    Exit Sub
Failed:
    Log "ERROR case=" & id & " stage=" & phase & " number=" & Err.Number & " " & Err.Description
End Sub

Private Sub SetMaterials()
    Dim b As Object, comp As Object, mat As Object, solids As Object, k As Long, j As Long, e As Long
    Dim compName As String, matName As String, modulus As Double, nu As Double, rho As Double, yield As Double
    Dim value As Double, td As Boolean
    Set solids = study.SolidManager
    Check solids.ComponentCount > 0, "empty Simulation model"
    For k = 0 To solids.ComponentCount - 1
        Set comp = solids.GetComponentAt(k, e)
        Check e = 0 And Not comp Is Nothing, "simulation component " & k & " code=" & e
        compName = comp.ComponentName
        matName = "FEA structural steel 355 MPa": modulus = 210000000000#: nu = 0.3: rho = 7850#: yield = 355000000#
        If InStr(compName, "V8_06_") Or InStr(compName, "V8_12_") Or InStr(compName, "V8_29_") Then
            matName = "FEA 7075-T6 nominal": modulus = 71700000000#: nu = 0.33: rho = 2810#: yield = 503000000#
        ElseIf InStr(compName, "V8_28_") Then
            matName = "FEA 6061-T6 provisional": modulus = 69000000000#: nu = 0.33: rho = 2700#: yield = 240000000#
        ElseIf InStr(compName, "FEA_") Then
            matName = "FEA idealized stiff connection": modulus = 2100000000000#: nu = 0.3: rho = 1#: yield = 355000000#
        End If
        For j = 0 To comp.SolidBodyCount - 1
            Set b = comp.GetSolidBodyAt(j, e)
            Check e = 0 And Not b Is Nothing, "body " & compName & " code=" & e
            Set mat = b.GetDefaultMaterial
            Check Not mat Is Nothing, "default material " & compName
            mat.MaterialName = matName
            mat.MaterialUnits = 0
            mat.ModelType = 0
            mat.SetPropertyByName2 "EX", modulus, False
            mat.SetPropertyByName2 "NUXY", nu, False
            mat.SetPropertyByName2 "DENS", rho, False
            mat.SetPropertyByName2 "SIGYLD", yield, False
            e = b.SetSolidBodyMaterial(mat)
            Check e = 0, "apply material " & compName & " code=" & e
            Set mat = b.GetSolidBodyMaterial
            value = mat.GetPropertyByName2(0, "EX", td)
            Check Abs(value / modulus - 1#) < 0.0001, "elastic modulus readback " & compName
            value = mat.GetPropertyByName2(0, "NUXY", td)
            Check Abs(value - nu) < 0.0001, "Poisson ratio readback " & compName
            value = mat.GetPropertyByName2(0, "DENS", td)
            Check Abs(value / rho - 1#) < 0.0001, "density readback " & compName
            value = mat.GetPropertyByName2(0, "SIGYLD", td)
            Check Abs(value / yield - 1#) < 0.0001, "yield readback " & compName
        Next
        Log "MATERIAL " & compName & " " & matName & " bodies=" & comp.SolidBodyCount
    Next
End Sub

Private Function Instance(ByVal prefix As String, ByVal side As Long) As SldWorks.Component2
    Dim k As Variant, c As SldWorks.Component2, bs As Variant
    For Each k In assy.GetComponents(True)
        Set c = k
        If InStr(c.Name2, prefix) = 1 And c.GetSuppression <> 0 Then
            If side = 0 Then
                Set Instance = c
                Exit Function
            End If
            bs = c.GetBox(False, False)
            If IsArray(bs) Then
                If Sgn(bs(0) + bs(3)) = side Then
                    Set Instance = c
                    Exit Function
                End If
            End If
        End If
    Next
    Check False, "cannot find component " & prefix & " side=" & side
End Function

Private Function FaceAt(ByVal c As SldWorks.Component2, ByVal axis As Long, ByVal at As Double) As SldWorks.Face2
    Set FaceAt = MatchFace(c, axis, at, 0, False)
End Function

Private Function StripFace(ByVal c As SldWorks.Component2, ByVal lane As Long) As SldWorks.Face2
    Set StripFace = MatchFace(c, 1, -0.112, SgnCenter(c) * lane, False)
End Function

Private Function SgnCenter(ByVal c As SldWorks.Component2) As Long
    Dim b As Variant
    b = c.GetBox(False, False)
    SgnCenter = Sgn(b(0) + b(3))
End Function

Private Function PanelFace(ByVal c As SldWorks.Component2) As SldWorks.Face2
    Set PanelFace = MatchFace(c, 1, 0#, 0, True)
End Function

Private Function MatchFace(ByVal c As SldWorks.Component2, ByVal axis As Long, ByVal at As Double, ByVal lane As Long, ByVal tilted As Boolean) As SldWorks.Face2
    Dim pd As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2, best As SldWorks.Face2
    Dim surf As SldWorks.Surface, a As Variant, v As Variant, bb As Variant, norm As Variant
    Dim fits As Boolean, area As Double
    Set pd = c.GetModelDoc2
    Check Not pd Is Nothing, "unresolved " & c.Name2
    For Each a In pd.GetBodies2(0, True)
        Set b = a
        For Each v In b.GetFaces
            Set f = v
            Set surf = f.GetSurface
            If surf.IsPlane Then
                bb = f.GetBox
                norm = f.Normal
                fits = Abs(bb(axis) - at) < 0.00005 And Abs(bb(axis + 3) - at) < 0.00005
                If lane <> 0 Then fits = fits And Sgn(bb(1 - axis) + bb(4 - axis)) = lane And bb(2) < 0.98 And bb(5) > 0.98
                If tilted Then fits = Abs(norm(1)) > 0.9 And Abs(norm(2)) > 0.2 And (bb(1) + bb(4)) / 2 > 0.11 And norm(1) > 0#
                If fits And f.GetArea > area Then
                    area = f.GetArea
                    Set best = f
                End If
            End If
        Next
    Next
    Check Not best Is Nothing, "face selection " & c.Name2 & " axis=" & axis & " at=" & at & " lane=" & lane
    Set MatchFace = c.GetCorrespondingEntity(best)
    Check Not MatchFace Is Nothing, "assembly face " & c.Name2
    If InStr(c.Name2, "FEA_Annular_") <> 1 Then Log "FACE " & c.Name2 & " area_m2=" & area
End Function

Private Sub ApplyGravity(ByVal face As SldWorks.Face2)
    Dim f As SldWorks.Feature, ref As SldWorks.RefPlane, tf As SldWorks.MathTransform
    Dim a As Variant, e As Long, g As Object, gx As Double, gy As Double, gz As Double
    Dim b1 As Double, b2 As Double, b3 As Double
    Set f = doc.FirstFeature
    Do While Not f Is Nothing
        If f.GetTypeName2 = "RefPlane" Then
            Set ref = f.GetSpecificFeature2
            Set tf = ref.Transform
            a = tf.ArrayData
            If Abs(a(8)) > 0.9999 Then Exit Do
        End If
        Set f = f.GetNextFeature
    Loop
    Check Not f Is Nothing, "XY gravity reference plane unavailable"
    Set g = loads.AddGravity(f, e)
    Check Not g Is Nothing And e = 0, "gravity code=" & e
    gy = 0#
    If activeCase = 2 Then gy = -2.94
    gx = gy * a(1): b2 = gy * a(4): gz = -9.81 * a(8)
    g.GravityBeginEdit
    g.Unit = 0
    g.ReverseDirectionAlongPlaneDir1_2 = (gx < 0#)
    g.SetGravitationalAcclerationValues Abs(gx), Abs(b2), Abs(gz)
    g.ReverseDirectionAlongPlaneDir2_2 = (activeCase = 2)
    g.ReverseDirectionNormalToPlane2 = True
    e = g.GravityEndEdit
    Check e = 0, "gravity commit " & e
    g.GetGravitationalAcclerationValues b1, b2, b3
    Log "GRAVITY " & f.Name & " local=" & b1 & "," & b2 & "," & b3 & " reversed=" & g.ReverseDirectionAlongPlaneDir1_2 & "," & g.ReverseDirectionAlongPlaneDir2_2 & "," & g.ReverseDirectionNormalToPlane2
End Sub

Private Sub Mass(ByVal face As SldWorks.Face2, ByVal m As Double, ByVal x As Double, ByVal y As Double, ByVal z As Double)
    Dim targets As Variant, values As Variant
    Dim remote As Object, e As Long, enabled As Boolean, enabledCode As Long
    targets = Array(face)
    values = Array(m, 0#, 0#, 0#, 0#, 0#, 0#)
    Log "REMOTE BEFORE CREATE kg=" & m
    Set remote = loads.AddRemoteLoad(1, (targets), 2, x, y, z, e)
    Log "REMOTE AFTER CREATE code=" & e
    Check Not remote Is Nothing And e = 0, "remote mass creation code=" & e
    remote.RemoteLoadBeginEdit
    remote.MassUnit = 2
    Log "REMOTE BEFORE SET"
    remote.SetMassValues2 True, (values)
    Log "REMOTE AFTER SET"
    e = remote.RemoteLoadEndEdit
    Log "REMOTE AFTER COMMIT code=" & e
    Check e = 0, "remote mass commit code=" & e
    values = remote.GetMassValues2(enabled)
    Log "REMOTE READBACK v2 enabled=" & enabled & " value_type=" & TypeName(values) & " type=" & remote.LoadType
    If Not MassMatches(values, m) Then
        values = remote.GetMassValues(enabledCode)
        Log "REMOTE READBACK legacy enabled=" & enabledCode & " value_type=" & TypeName(values)
    End If
    If Not MassMatches(values, m) Then
        values = Array(m, 0#, 0#, 0#, 0#, 0#, 0#)
        remote.RemoteLoadBeginEdit
        remote.SetMassValues 1, (values)
        e = remote.RemoteLoadEndEdit
        Check e = 0, "legacy remote mass code=" & e
        values = remote.GetMassValues(enabledCode)
        Log "REMOTE READBACK legacy after set enabled=" & enabledCode & " value_type=" & TypeName(values)
    End If
    Check MassMatches(values, m), "remote mass magnitude not confirmed"
    Check remote.LoadType = 1, "remote mass type not confirmed"
    Log "MASS " & m & " at " & x & "," & y & "," & z
End Sub

Private Function MassMatches(ByVal values As Variant, ByVal expected As Double) As Boolean
    If Not IsArray(values) Then Exit Function
    Log "REMOTE READBACK ARRAY lower=" & LBound(values) & " upper=" & UBound(values)
    If UBound(values) < LBound(values) Then Exit Function
    If Not IsNumeric(values(LBound(values))) Then Exit Function
    Log "REMOTE READBACK MASS kg=" & values(LBound(values))
    MassMatches = Abs(values(LBound(values)) - expected) < 0.0001
End Function

Private Sub Wrench(ByVal face As SldWorks.Face2, ByVal x As Double, ByVal y As Double, ByVal z As Double, ByVal fx As Double, ByVal fy As Double, ByVal fz As Double, ByVal mx As Double, ByVal my As Double, ByVal mz As Double)
    Dim targets As Variant, r As Object, e As Long
    targets = Array(face)
    Set r = loads.AddRemoteLoad(0, (targets), 2, x, y, z, e)
    Check Not r Is Nothing And e = 0, "remote force creation code=" & e
    r.RemoteLoadBeginEdit
    r.ForceUnit = 0
    r.MomentUnit = 0
    r.SetForceOrTranslationValues2 True, fx <> 0#, fx, fy <> 0#, fy, fz <> 0#, fz
    If mx <> 0# Or my <> 0# Or mz <> 0# Then r.SetMomentOrRotationValues2 True, mx <> 0#, mx, my <> 0#, my, mz <> 0#, mz
    e = r.RemoteLoadEndEdit
    Check e = 0, "remote force commit code=" & e
    Log "WRENCH F=" & fx & "," & fy & "," & fz & " M=" & mx & "," & my & "," & mz & " at " & x & "," & y & "," & z
End Sub

Private Sub RunAndRead(ByVal label As String)
    Dim mesh As Object, result As Object, e As Long
    Dim resultPath As String
    resultPath = root & "Results\" & label & "\raw.txt"
    Set mesh = study.Mesh
    phase = "high-order curvature mesh"
    mesh.Quality = 1
    mesh.MesherType = 1
    mesh.Unit = 0
    mesh.MaxElementSize = 12#
    mesh.MinElementSize = 8#
    e = study.CreateMesh(0, 12#, 8#)
    Log "MESH " & label & " code=" & e & " nodes=" & mesh.NodeCount & " elements=" & mesh.ElementCount
    Check e = 0 And mesh.ElementCount > 0, "mesh failed " & e
    phase = "solver"
    e = study.RunAnalysis
    Log "SOLVER " & label & " code=" & e
    Check e = 0, "solver error " & e
    Set result = study.Results
    Check Not result Is Nothing, "result API unavailable"
    phase = "numeric results"
    If activeCase = 5 Then
        Dump resultPath, "frequency_raw", result.GetResonantFrequencies(e), e
        Dump resultPath, "participation_raw", result.GetMassParticipation(e), e
    Else
        Dump resultPath, "stress_Pa_minmax", result.GetMinMaxStress(9, 0, 1, Nothing, 0, e), e
        Dump resultPath, "displacement_mm_minmax", result.GetMinMaxDisplacement(3, 1, Nothing, 0, e), e
    End If
    Log "RESULTS ARCHIVED " & label
    WriteLine root & "Results\" & label & "\completed_corrected.txt", label & " solver returned zero"
End Sub

Private Sub Dump(ByVal path As String, ByVal key As String, ByVal vals As Variant, ByVal e As Long)
    Dim item As Variant, line As String
    line = key & ",api_error=" & e
    If IsArray(vals) Then
        For Each item In vals
            line = line & "," & CStr(item)
        Next
    End If
    WriteLine path, line
End Sub

Private Function Exists(ByVal path As String) As Boolean
    Exists = Len(Dir$(path)) > 0
End Function

Private Sub Check(ByVal ok As Boolean, ByVal reason As String)
    If Not ok Then Err.Raise 4201, , reason
End Sub

Private Sub Log(ByVal message As String)
    WriteLine root & "Audit\CosmosWorks_Studies.txt", Format$(Now, "yyyy-mm-dd hh:nn:ss") & " " & message
End Sub

Private Sub WriteLine(ByVal path As String, ByVal message As String)
    Dim f As Integer
    f = FreeFile
    Open path For Append As #f
    Print #f, message
    Close #f
End Sub
