Attribute VB_Name = "AssembleAll"
'=====================================================================
' model_ full machine auto assembly macro (ASCII only)
' Units: SolidWorks API uses METERS (1 mm = 0.001 m)
' This build adds STAGE TRACKING so an error tells you exactly where it died.
'=====================================================================
Option Explicit

Private Const MM As Double = 0.001
Private gStage As String

Private Function MakeXform(ByRef swApp As Object, ByVal rotZDeg As Double, _
                           ByVal tx As Double, ByVal ty As Double, ByVal tz As Double) As Object
    Dim mu As Object, xf As Object
    Dim arr(15) As Double
    Dim a As Double, c As Double, s As Double

    Set MakeXform = Nothing
    a = rotZDeg * 3.14159265358979 / 180#
    c = Cos(a)
    s = Sin(a)
    arr(0) = c:   arr(1) = -s:  arr(2) = 0#:  arr(3) = 0#
    arr(4) = s:   arr(5) = c:   arr(6) = 0#:  arr(7) = 0#
    arr(8) = 0#:  arr(9) = 0#:  arr(10) = 1#: arr(11) = 0#
    arr(12) = tx: arr(13) = ty: arr(14) = tz: arr(15) = 1#

    On Error Resume Next
    Set mu = swApp.GetMathUtility
    If Not mu Is Nothing Then Set xf = mu.CreateTransform(arr)
    On Error GoTo 0
    If Not xf Is Nothing Then Set MakeXform = xf
End Function

Private Function AddPart(ByRef asm As Object, ByVal path As String, _
                         ByVal xm As Double, ByVal ym As Double, ByVal zm As Double, _
                         ByRef xf As Object) As Object
    Dim c As Object, vArr As Variant

    Set AddPart = Nothing
    If asm Is Nothing Then Exit Function

    On Error Resume Next
    Set c = asm.AddComponent4(path, "", xm, ym, zm)
    On Error GoTo 0

    If c Is Nothing Then
        vArr = Array(xm, ym, zm)
        On Error Resume Next
        Set c = asm.AddComponent5(path, 0, "", 0, "", False, vArr)
        On Error GoTo 0
    End If

    If Not c Is Nothing Then
        If Not xf Is Nothing Then
            On Error Resume Next
            c.Transform2 = xf
            On Error GoTo 0
        End If
    End If
    Set AddPart = c
End Function

Sub main()
    Dim swApp As Object, asm As Object, comp As Object
    Dim errs As Long, n As Long, i As Long
    Dim base As String, baseUp As String
    Dim asmOut As String, stepOut As String
    Dim okList As String, missList As String
    Dim savedAsm As Boolean, savedStep As Boolean
    Dim msg As String
    Dim fixedFiles As Variant
    Dim xf As Object
    Dim xArm7 As String, wujiL As String, wujiR As String

    On Error GoTo EH

    gStage = "0-init"
    Set swApp = Application.SldWorks
    If swApp Is Nothing Then
        MsgBox "Application.SldWorks is Nothing. Run the macro from inside SolidWorks."
        Exit Sub
    End If

    base = "E:\research\robot_body\output\model_\parts\"
    baseUp = "E:\research\robot_body\"
    xArm7 = baseUp & "xArm 7 (XS1305).step"
    wujiL = "E:\research\robot_body\output\model_\downloads\wuji_hand2\wuji-hand2-description-left_beta1_with_mount_step.STEP"
    wujiR = "E:\research\robot_body\output\model_\downloads\wuji_hand2\wuji-hand2-description-right_beta1_with_mount_step.STEP"
    asmOut = "E:\research\robot_body\output\model_\assembly\model_full_assembly.SLDASM"
    stepOut = "E:\research\robot_body\output\model_\assembly\model_full_assembly.step"

    ' ---------- 1 new assembly ----------
    gStage = "1-NewDocument"
    Dim tpl As String
    tpl = swApp.GetUserPreferenceStringValue(9)      ' 9 = swDefaultTemplateAssembly
    If tpl = "" Then tpl = "C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Asm_tpl.asmdot"
    If Dir(tpl) = "" Then tpl = "C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Asm_tpl.asmdot"

    Set asm = swApp.NewDocument(tpl, 0, 0, 0)
    If asm Is Nothing Then
        MsgBox "Stage 1 FAILED: NewDocument returned Nothing." & vbCrLf & vbCrLf & _
               "Template tried: " & tpl
        Exit Sub
    End If

    ' verify it really is an assembly (2 = swDocASSEMBLY)
    If asm.GetType <> 2 Then
        MsgBox "Stage 1 FAILED: created document is NOT an assembly." & vbCrLf & vbCrLf & _
               "GetType = " & asm.GetType & "   (2 = assembly, 1 = part, 3 = drawing)" & vbCrLf & _
               "Template used: " & tpl & vbCrLf & vbCrLf & _
               "Fix: Tools > Options > System Options > Default Templates" & vbCrLf & _
               "     set a valid assembly template for 'Assembly'.", vbCritical, "Not an assembly"
        Exit Sub
    End If

    n = 0
    okList = ""
    missList = ""

    ' ---------- 2 fixed parts ----------
    gStage = "2-fixed parts"
    fixedFiles = Array( _
        "model_01_chassis.step", _
        "model_02_rotary_table.step", _
        "model_03_transition_plate.step", _
        "model_04_column_s1.step", _
        "model_05_column_s2.step", _
        "model_06_column_s3.step", _
        "model_07_column_base_flange.step", _
        "model_08_column_top_cap.step", _
        "model_09_torso_shell.step")

    For i = 0 To UBound(fixedFiles)
        gStage = "2-fixed parts [" & fixedFiles(i) & "]"
        If Dir(base & fixedFiles(i)) <> "" Then
            Set comp = AddPart(asm, base & fixedFiles(i), 0#, 0#, 0#, Nothing)
            If Not comp Is Nothing Then
                n = n + 1
                okList = okList & "  " & fixedFiles(i) & vbCrLf
            Else
                missList = missList & "  " & fixedFiles(i) & "  (INSERT FAILED)" & vbCrLf
            End If
        Else
            missList = missList & "  " & fixedFiles(i) & "  (FILE NOT FOUND)" & vbCrLf
        End If
    Next i

    ' ---------- 3 head ----------
    gStage = "3-head"
    If Dir(base & "model_17_combined_head.step") <> "" Then
        Set comp = AddPart(asm, base & "model_17_combined_head.step", 0#, 0#, 0.994, Nothing)
        If Not comp Is Nothing Then
            n = n + 1
            okList = okList & "  head (Z+994mm)" & vbCrLf
        Else
            missList = missList & "  head  (INSERT FAILED)" & vbCrLf
        End If
    Else
        missList = missList & "  head  (FILE NOT FOUND)" & vbCrLf
    End If

    ' ---------- 4 arms ----------
    gStage = "4-arms"
    If Dir(xArm7) <> "" Then
        gStage = "4-arms LEFT"
        Set xf = MakeXform(swApp, 90#, (-240# + 17.7) * MM, 0#, 947# * MM)
        Set comp = AddPart(asm, xArm7, 0#, 0#, 0#, xf)
        If Not comp Is Nothing Then
            n = n + 1
            okList = okList & "  xArm7 LEFT (Rz+90)" & vbCrLf
        Else
            missList = missList & "  xArm7 LEFT  (INSERT FAILED)" & vbCrLf
        End If

        gStage = "4-arms RIGHT"
        Set xf = MakeXform(swApp, -90#, (240# - 17.7) * MM, 0#, 947# * MM)
        Set comp = AddPart(asm, xArm7, 0#, 0#, 0#, xf)
        If Not comp Is Nothing Then
            n = n + 1
            okList = okList & "  xArm7 RIGHT (Rz-90)" & vbCrLf
        Else
            missList = missList & "  xArm7 RIGHT (INSERT FAILED)" & vbCrLf
        End If
    Else
        missList = missList & "  xArm 7  (FILE NOT FOUND)" & vbCrLf
    End If

    ' ---------- 5 hands ----------
    gStage = "5-hands LEFT"
    If Dir(wujiL) <> "" Then
        Set xf = MakeXform(swApp, 0#, 0#, 0#, 0#)
        Set comp = AddPart(asm, wujiL, -844.1 * MM, 0#, 947# * MM, xf)
        If Not comp Is Nothing Then
            n = n + 1
            okList = okList & "  Wuji LEFT (X=-844.1)" & vbCrLf
        Else
            missList = missList & "  Wuji LEFT  (INSERT FAILED)" & vbCrLf
        End If
    Else
        missList = missList & "  Wuji LEFT  (FILE NOT FOUND)" & vbCrLf
    End If

    gStage = "5-hands RIGHT"
    If Dir(wujiR) <> "" Then
        Set xf = MakeXform(swApp, 180#, 0#, 0#, 0#)
        Set comp = AddPart(asm, wujiR, 844.1 * MM, 0#, 947# * MM, xf)
        If Not comp Is Nothing Then
            n = n + 1
            okList = okList & "  Wuji RIGHT (X=+844.1)" & vbCrLf
        Else
            missList = missList & "  Wuji RIGHT (INSERT FAILED)" & vbCrLf
        End If
    Else
        missList = missList & "  Wuji RIGHT (FILE NOT FOUND)" & vbCrLf
    End If

    ' ---------- 6 rebuild ----------
    gStage = "6-rebuild"
    On Error Resume Next
    asm.EditRebuild3
    asm.ViewZoomtofit2
    On Error GoTo EH

    ' ---------- 7 save ----------
    gStage = "7-save SLDASM"
    On Error Resume Next
    asm.Extension.SaveAs3 asmOut, 0, 2, Nothing, Nothing, errs
    On Error GoTo EH
    savedAsm = (Dir(asmOut) <> "")

    gStage = "7-save STEP"
    On Error Resume Next
    asm.Extension.SaveAs3 stepOut, 0, 2, Nothing, Nothing, errs
    On Error GoTo EH
    savedStep = (Dir(stepOut) <> "")

    ' ---------- 8 report ----------
    gStage = "8-report"
    msg = "Assembly finished. Inserted " & n & " components." & vbCrLf & vbCrLf
    If okList <> "" Then msg = msg & "Inserted:" & vbCrLf & okList & vbCrLf
    If missList <> "" Then msg = msg & "Problems:" & vbCrLf & missList & vbCrLf
    msg = msg & "Save SLDASM: " & IIf(savedAsm, "OK", "FAILED") & vbCrLf
    msg = msg & "  " & asmOut & vbCrLf & vbCrLf
    msg = msg & "Save STEP: " & IIf(savedStep, "OK", "FAILED") & vbCrLf
    msg = msg & "  " & stepOut
    MsgBox msg, vbInformation, "model_ full assembly"
    Exit Sub

EH:
    MsgBox "ERROR at stage: " & gStage & vbCrLf & vbCrLf & _
           "Err " & Err.Number & ": " & Err.Description & vbCrLf & vbCrLf & _
           "Inserted so far: " & n & vbCrLf & _
           "Set progress in SW saved? " & IIf(savedAsm, "yes", "no"), _
           vbCritical, "model_ assembly failed"
End Sub
