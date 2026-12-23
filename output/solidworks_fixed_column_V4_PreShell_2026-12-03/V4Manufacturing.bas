Attribute VB_Name = "V4Manufacturing"
Option Explicit
Private sw As SldWorks.SldWorks
Private model As SldWorks.ModelDoc2
Private assembly As SldWorks.AssemblyDoc
Private logId As Integer
Private stage As String
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"

Public Sub BuildHoles()
    Dim oldDim As Boolean, names As Variant, item As Variant, p As SldWorks.ModelDoc2
    Dim z As Long, sx As Variant, sz As Variant, xc As Variant, zc As Variant, context As String
    On Error GoTo Failed
    Set sw = Application.SldWorks
    logId = FreeFile
    Open folder & "\verification_V4.txt" For Append As #logId
    oldDim = sw.GetUserPreferenceToggle(10)
    sw.SetUserPreferenceToggle 10, False
    names = Array("02_Column","03_Rail_Left","04_Rail_Right","06_Carrier","07_Block_Lower_Left","08_Block_Upper_Left","09_Block_Lower_Right","10_Block_Upper_Right","11_Nut","17_Nut_Bracket","18_Motor_Mount","20_Fall_Arrestor")
    For Each item In names
        context = CStr(item)
        Set p = OpenModel(PartPath(context), 1, False)
        On Error GoTo PartFailed
        Select Case Left$(context, 2)
            Case "02": ColumnHoles p
            Case "03", "04": RailHoles p
            Case "06": CarrierHoles p
            Case "07", "08", "09", "10": BlockHoles p
            Case "11": SetCatalogMass p, 1.11, "Requested FSCEW mass; supplier variant pending."
            Case "17": NutBracketHoles p
            Case "18": MotorPilot p
            Case "20": SetCatalogMass p, 0.64, "Zimmer candidate assembly mass; spacer confirmation pending."
        End Select
        CheckFeatures p
        SaveNative p
        WriteLog "MANUFACTURING PART SAVED " & context
NextPart:
        On Error GoTo Failed
    Next
    sw.SetUserPreferenceToggle 10, oldDim
    Close #logId
    Exit Sub
PartFailed:
    WriteLog "V4 PART ERROR " & context & " " & Err.Number & " " & Err.Description
    Resume NextPart
Failed:
    Dim msg As String
    msg = "V4 MANUFACTURING ERROR part=" & context & " " & Err.Number & " " & Err.Description
    On Error Resume Next
    sw.SetUserPreferenceToggle 10, oldDim
    If logId > 0 Then
        WriteLog msg
        Close #logId
    End If
End Sub

Private Sub ColumnHoles(ByVal d As SldWorks.ModelDoc2)
    Dim x As Variant, z As Long
    If FindFeature(d, "V4_S355NH_R20") Is Nothing Then
        RemoveFeature d, "V3_Rail_Mounting_Strips", True
        RemoveFeature d, "V3_Tube_350x250x12p5", False
        StartXY d
        d.SketchManager.AddToDB = True
        RoundedBox d, 175, 125, 20
        RoundedBox d, 162.5, 112.5, 7.5
        d.SketchManager.AddToDB = False
        ExtrudeXY d, "V4_S355NH_R20", 0, 1300, False
        StartXY d
        d.SketchManager.AddToDB = True
        PolygonXY d, Array(-143,-125,-97,-125,-97,-158,-131.5,-158,-131.5,-162,-143,-162)
        RectangleXY d, 97,-158,143,-125
        d.SketchManager.AddToDB = False
        ExtrudeXY d, "V4_Rail_Mounting_Strips", 45, 1210, False
    End If
    If Not d.GetActiveSketch2 Is Nothing Then d.SketchManager.InsertSketch True
    SaveNative d
    If FindFeature(d, "V4_M6x1_40_TAP_DRILLS") Is Nothing Then
        StartOnFace d, 1, -158
        For Each x In Array(-120#, 120#)
            For z = 80 To 1220 Step 60
                FaceCircle d, CDbl(x), -158, z, 2.5
            Next
        Next
        CutFace d, "V4_M6x1_40_TAP_DRILLS", 17, 0
        PutProperty d, "V4_Thread_Rails", "40 x M6x1-6H; 14 mm effective; pilot nominal depth 17 mm"
    End If
End Sub

Private Sub RailHoles(ByVal d As SldWorks.ModelDoc2)
    Dim z As Long
    If FindFeature(d, "V4_Rail_20_Through") Is Nothing Then
        StartOnFace d, 1, -45
        For z = 30 To 1170 Step 60
            FaceCircle d, 0, -45, z, 3.5
        Next
        CutFace d, "V4_Rail_20_Through", 0, 0
    End If
    If FindFeature(d, "V4_Rail_20_CBore") Is Nothing Then
        StartOnFace d, 1, -45
        For z = 30 To 1170 Step 60
            FaceCircle d, 0, -45, z, 5.5
        Next
        CutFace d, "V4_Rail_20_CBore", 9, 0
    End If
    SetCatalogMass d, 3.85, "HIWIN HG 3.21 kg/m x 1.2 m rounded."
End Sub

Private Sub CarrierHoles(ByVal d As SldWorks.ModelDoc2)
    If FindFeature(d, "V4_Block_Clearance_16") Is Nothing Then
        StartOnFace d, 1, -22
        CarrierPattern d, 3.3
        CutFace d, "V4_Block_Clearance_16", 0, 0
    End If
    If FindFeature(d, "V4_Block_90deg_CSK_16") Is Nothing Then
        StartOnFace d, 1, -22
        CarrierPattern d, 6.72
        CutFace d, "V4_Block_90deg_CSK_16", 3.42, 45
    End If
    PutProperty d, "V4_Block_Attachment", "16 x 6.6 through; 90 degrees x 13.44 nominal countersink; verify fastener engagement"
End Sub

Private Sub CarrierPattern(ByVal d As SldWorks.ModelDoc2, ByVal r As Double)
    Dim x As Variant, z As Variant, dx As Variant, dz As Variant
    For Each x In Array(-120#, 120#)
        For Each z In Array(210#, 550#)
            For Each dx In Array(-17.5, 17.5)
                For Each dz In Array(-17.5, 17.5)
                    FaceCircle d, CDbl(x + dx), -22, CDbl(z + dz), r
                Next
            Next
        Next
    Next
End Sub

Private Sub BlockHoles(ByVal d As SldWorks.ModelDoc2)
    Dim x As Variant, z As Variant
    If FindFeature(d, "V4_Block_M6_Pilot") Is Nothing Then
        StartOnFace d, 1, -31.5
        For Each x In Array(-17.5, 17.5)
            For Each z In Array(22.5, 57.5)
                FaceCircle d, CDbl(x), -31.5, CDbl(z), 2.5
            Next
        Next
        CutFace d, "V4_Block_M6_Pilot", 8, 0
        PutProperty d, "V4_Block_Tap", "4 x M6, nominal 8 mm per HIWIN; thread symbols described in properties"
    End If
    SetCatalogMass d, 0.51, "HIWIN HGH25CA published unit mass."
End Sub

Private Sub NutBracketHoles(ByVal d As SldWorks.ModelDoc2)
    Dim angle As Variant, rad As Double
    If FindFeature(d, "V4_Axial_Seat_M6") Is Nothing Then
        RemoveFeature d, "Carrier_Mounting_Web", False
        RemoveFeature d, "Axial_Flange_Seat", False
        StartXY d
        d.SketchManager.AddToDB = True
        RectangleXY d, -40,-37,40,33
        CircleXY d,0,0,20.5
        For Each angle In Array(22.5, 67.5, 112.5, 157.5, 247.5, 292.5)
            rad = CDbl(angle) * 3.14159265358979 / 180#
            CircleXY d, 25.5 * Cos(rad), 25.5 * Sin(rad), 2.5
        Next
        d.SketchManager.AddToDB = False
        ExtrudeXY d, "V4_Axial_Seat_M6", -12, 12, True
        StartXY d
        RectangleXY d, -40,-37,40,-32
        ExtrudeXY d, "Carrier_Mounting_Web", 0, 35, True
        PutProperty d, "V4_M6_Nut_Bracket", "6 x M6 x 1 through; PCD 51; phase inherited from V3 and kept coaxial with nut envelope"
    End If
End Sub

Private Sub MotorPilot(ByVal d As SldWorks.ModelDoc2)
    Dim ox As Variant, oy As Variant, p As Double
    If FindFeature(d, "V4_Pilot_70x3p5") Is Nothing Then
        If FindFeature(d, "V4_Motor_Flange_Plate") Is Nothing Then
            RemoveFeature d, "80_Frame_Motor_Interface", False
            StartXY d
            d.SketchManager.AddToDB = True
            RectangleXY d,-50,-50,50,50
            CircleXY d,0,0,12
            p = 45 / Sqr(2)
            For Each ox In Array(-p,p)
                For Each oy In Array(-p,p)
                    CircleXY d,CDbl(ox),CDbl(oy),3.3
                Next
            Next
            d.SketchManager.AddToDB = False
            ExtrudeXY d,"V4_Motor_Flange_Plate",65,8,True
        End If
        StartOnFace d, 2, 73
        FaceCircle d,0,0,73,35
        CutFace d,"V4_Pilot_70x3p5",3.5,0
        PutProperty d,"V4_Servo_Design","ECM-B3M-C20810SS1 candidate with brake; RS1 suffix is without brake."
    End If
End Sub

Private Sub RoundedBox(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal r As Double)
    Dim sk As SldWorks.SketchManager
    Set sk = d.SketchManager
    x = x / 1000: y = y / 1000: r = r / 1000
    WireLine sk,-x+r,-y,x-r,-y
    WireArc sk,x-r,-y+r,x-r,-y,x,-y+r
    WireLine sk,x,-y+r,x,y-r
    WireArc sk,x-r,y-r,x,y-r,x-r,y
    WireLine sk,x-r,y,-x+r,y
    WireArc sk,-x+r,y-r,-x+r,y,-x,y-r
    WireLine sk,-x,y-r,-x,-y+r
    WireArc sk,-x+r,-y+r,-x,-y+r,-x+r,-y
End Sub

Private Sub WireLine(ByVal sk As SldWorks.SketchManager, ByVal x As Double, ByVal y As Double, ByVal ex As Double, ByVal ey As Double)
    Dim t As Object
    Set t = sk.CreateLine(x,y,0,ex,ey,0)
    Must Not t Is Nothing, "rounded tube side"
End Sub

Private Sub WireArc(ByVal sk As SldWorks.SketchManager, ByVal x As Double, ByVal y As Double, ByVal sx As Double, ByVal sy As Double, ByVal ex As Double, ByVal ey As Double)
    Dim t As Object
    Set t = sk.CreateArc(x,y,0,sx,sy,0,ex,ey,0,1)
    Must Not t Is Nothing, "rounded tube corner"
End Sub

Private Sub StartOnFace(ByVal d As SldWorks.ModelDoc2, ByVal axis As Long, ByVal coordinate As Double)
    Dim p As SldWorks.PartDoc, b As SldWorks.Body2, f As SldWorks.Face2, best As SldWorks.Face2
    Dim shape As Variant, item As Variant, q As Variant, bestArea As Double, area As Double
    Dim sketch As SldWorks.Sketch
    Set p = d
    Set sketch = d.GetActiveSketch2
    If Not sketch Is Nothing Then d.SketchManager.InsertSketch True
    d.ClearSelection2 True
    For Each shape In p.GetBodies2(0,False)
        Set b = shape
        For Each item In b.GetFaces
            Set f = item
            If f.GetSurface.IsPlane Then
                q = f.GetBox
                If Abs(q(axis) * 1000 - coordinate) < 0.01 And Abs(q(axis+3) * 1000 - coordinate) < 0.01 Then
                    area = f.GetArea
                    If area > bestArea Then
                        Set best = f
                        bestArea = area
                    End If
                End If
            End If
        Next
    Next
    Must Not best Is Nothing, "datum plane absent: axis " & axis & " coord " & coordinate
    Must best.Select4(False, Nothing), "select exterior drilling datum"
    d.SketchManager.InsertSketch True
    d.SketchManager.AddToDB = True
End Sub

Private Sub FaceCircle(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal z As Double, ByVal r As Double)
    Dim u As SldWorks.MathUtility, p As SldWorks.MathPoint, a As Variant, sk As SldWorks.Sketch, t As SldWorks.SketchSegment
    Set u = sw.GetMathUtility
    Dim origin(2) As Double
    origin(0)=x/1000: origin(1)=y/1000: origin(2)=z/1000
    a=origin
    Set p = u.CreatePoint(a)
    Set sk = d.GetActiveSketch2
    Set p = p.MultiplyTransform(sk.ModelToSketchTransform)
    a = p.ArrayData
    Must Abs(a(2)) < 0.00001, "typed hole point and sketch plane mismatch at " & x & "," & y & "," & z & ", local z=" & a(2) * 1000
    Set t = d.SketchManager.CreateCircleByRadius(a(0),a(1),0,r/1000)
    Must Not t Is Nothing, "create hole at " & x & "," & y & "," & z
End Sub

Private Sub CutFace(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal depth As Double, ByVal taper As Double)
    Dim ft As SldWorks.Feature, k As Long, rev As Variant, dep As Double, rad As Double
    d.SketchManager.AddToDB = False
    If depth = 0 Then k = 1
    dep = depth / 1000
    If dep = 0 Then dep = 0.01
    rad = taper * 3.14159265358979 / 180
    For Each rev In Array(False, True)
        d.ClearSelection2 True
        Set ft = d.FeatureManager.FeatureCut4(True,False,CBool(rev),k,0,dep,dep,taper<>0,False,False,False,rad,0#,False,False,False,False,False,True,True,False,False,False,0,0#,False,False)
        If Not ft Is Nothing Then Exit For
    Next
    Must Not ft Is Nothing, "solid hole feature " & name
    ft.Name = name
    CheckFeatures d
End Sub

Private Sub PutProperty(ByVal d As SldWorks.ModelDoc2, ByVal key As String, ByVal note As String)
    Dim result As Long
    result = d.Extension.CustomPropertyManager("").Add3(key, 30, note, 2)
End Sub

Private Sub SetCatalogMass(ByVal d As SldWorks.ModelDoc2, ByVal kg As Double, ByVal source As String)
    Dim prop As SldWorks.MassProperty, ok As Boolean
    PutProperty d,"V4_Catalog_Mass_kg",Format$(kg,"0.000")
    PutProperty d,"V4_Catalog_Mass_Source",source
    Set prop = d.Extension.CreateMassProperty
    prop.UseSystemUnits = True
    ok = prop.SetOverrideMassValue(kg, 2, Empty)
    If ok Then prop.OverrideMass = True
    WriteLog d.GetTitle & " declared_catalog_kg=" & kg & " mass_override=" & ok & " measured_kg=" & prop.Mass
End Sub

Private Function OpenModel(ByVal path As String, ByVal kind As Long, ByVal readOnly As Boolean) As SldWorks.ModelDoc2
    Dim d As SldWorks.ModelDoc2, current As SldWorks.ModelDoc2, errors As Long, warnings As Long, options As Long
    Set d = sw.GetOpenDocumentByName(path)
    options = 1
    If readOnly Then options = 3
    If d Is Nothing Then Set d = sw.OpenDoc6(path, kind, options, "", errors, warnings)
    Must Not d Is Nothing, "open " & path & " code=" & errors
    Must errors = 0, "open errors " & errors
    Must StrComp(d.GetPathName, path, vbTextCompare) = 0, "wrong opened document: " & d.GetPathName
    Set current = sw.ActivateDoc3(d.GetTitle, False, 2, errors)
    Must Not current Is Nothing, "activate " & d.GetTitle & " code=" & errors
    Set OpenModel = d
End Function

Private Function PartPath(ByVal stem As String) As String
    PartPath = folder & "\Parts\V4_" & stem & ".SLDPRT"
End Function

Private Sub CheckFeatures(ByVal d As SldWorks.ModelDoc2)
    Dim f As SldWorks.Feature
    Dim forced As Boolean, edited As Boolean, needed As Boolean
    forced = d.ForceRebuild3(False)
    edited = d.EditRebuild3
    needed = d.Extension.NeedsRebuild
    WriteLog "rebuild force=" & forced & " edit=" & edited & " needs=" & needed
    Set f = d.FirstFeature
    Do While Not f Is Nothing
        CheckFeature f
        Set f = f.GetNextFeature
    Loop
    Must Not needed, "document still needs rebuild"
End Sub

Private Sub CheckFeature(ByVal f As SldWorks.Feature)
    Dim subf As SldWorks.Feature, warn As Boolean, code As Long
    code = f.GetErrorCode2(warn)
    If code <> 0 Then
        WriteLog "feature=" & f.Name & " code=" & code & " warning=" & warn
        Must warn, "feature error " & f.Name & " code=" & code
    End If
    Set subf = f.GetFirstSubFeature
    Do While Not subf Is Nothing
        CheckFeature subf
        Set subf = subf.GetNextSubFeature
    Loop
End Sub

Private Sub Must(ByVal condition As Boolean, ByVal detail As String)
    If CStr(condition) <> "True" Then Err.Raise 4101, "ColumnV4", detail
End Sub

Private Sub WriteLog(ByVal message As String)
    Print #logId, message
    Close #logId
    Open folder & "\verification_V4.txt" For Append As #logId
End Sub

Private Sub SaveNative(ByVal d As SldWorks.ModelDoc2)
    Dim e As Long, w As Long, ok As Boolean
    Must Left$(LCase$(d.GetPathName), Len(folder) + 1) = LCase$(folder & "\"), "refuse writing outside V4"
    ok = d.Save3(1, e, w)
    WriteLog "save native " & d.GetPathName & " status=" & ok & " error=" & e & " warning=" & w
    Must ok And e = 0, "native save error"
End Sub

Private Function FindFeature(ByVal d As SldWorks.ModelDoc2, ByVal name As String) As SldWorks.Feature
    Dim f As SldWorks.Feature
    Set f = d.FirstFeature
    Do While Not f Is Nothing
        If f.Name = name Then
            Set FindFeature = f
            Exit Function
        End If
        Set f = f.GetNextFeature
    Loop
End Function

Private Sub RemoveFeature(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal optionalFeature As Boolean)
    Dim f As SldWorks.Feature, ok As Boolean
    If d.GetType = 2 Then
        Set f = assembly.FeatureByName(name)
    Else
        Set f = FindFeature(d, name)
    End If
    If f Is Nothing Then
        Must optionalFeature, "missing feature " & name
        Exit Sub
    End If
    d.ClearSelection2 True
    Must f.Select2(False, 0), "select " & name
    ok = d.Extension.DeleteSelection2(1)
    Must CStr(ok) = "True", "delete derived feature " & name
    d.ClearSelection2 True
End Sub

Private Sub StartXY(ByVal d As SldWorks.ModelDoc2)
    Dim p As SldWorks.Feature
    d.ClearSelection2 True
    Set p = Plane(d, 2)
    Must p.Select2(False, 0), "select XY"
    d.SketchManager.InsertSketch True
End Sub

Private Function Plane(ByVal docOrComponent As Object, ByVal axis As Long) As SldWorks.Feature
    Dim f As SldWorks.Feature, definition As SldWorks.RefPlane, t As Variant, xf As SldWorks.MathTransform
    Dim c As SldWorks.Component2, d As SldWorks.ModelDoc2
    If TypeOf docOrComponent Is SldWorks.Component2 Then
        Set c = docOrComponent
        Set f = c.FirstFeature
    Else
        Set d = docOrComponent
        Set f = d.FirstFeature
    End If
    Do While Not f Is Nothing
        If f.GetTypeName2 = "RefPlane" Then
            Set definition = f.GetSpecificFeature2
            Set xf = definition.Transform
            t = xf.ArrayData
            If Abs(t(6 + axis)) > 0.999 Then
                Set Plane = f
                Exit Function
            End If
        End If
        Set f = f.GetNextFeature
    Loop
    If Not c Is Nothing Then
        Must False, "missing " & c.Name2 & " reference plane axis " & axis
    Else
        Must False, "missing assembly reference plane axis " & axis
    End If
End Function

Private Sub ExtrudeXY(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal startMM As Double, ByVal depthMM As Double, ByVal merge As Boolean)
    Dim f As SldWorks.Feature, p As SldWorks.Feature, orientation As Variant
    Dim rev As Boolean, offsetReverse As Boolean, startType As Long
    Set p = Plane(d, 2)
    orientation = p.GetSpecificFeature2.Transform.ArrayData
    rev = orientation(8) < 0
    If startMM <> 0 Then startType = 3
    offsetReverse = rev Xor (startMM < 0)
    d.ClearSelection2 True
    Set f = d.FeatureManager.FeatureExtrusion3(True, False, rev, 0, 0, depthMM / 1000, 0#, False, False, False, False, 0#, 0#, False, False, False, False, merge, True, True, startType, Abs(startMM) / 1000, offsetReverse)
    Must Not f Is Nothing, "extrude " & name
    f.Name = name
    CheckFeatures d
End Sub

Private Sub PolygonXY(ByVal d As SldWorks.ModelDoc2, ByVal q As Variant)
    Dim i As Long, j As Long, seg As SldWorks.SketchSegment
    d.SketchManager.AddToDB = True
    For i = 0 To UBound(q) Step 2
        j = (i + 2) Mod (UBound(q) + 1)
        Set seg = d.SketchManager.CreateLine(q(i) / 1000, q(i + 1) / 1000, 0#, q(j) / 1000, q(j + 1) / 1000, 0#)
        If seg Is Nothing Then d.SketchManager.AddToDB = False
        Must Not seg Is Nothing, "polygon sketch segment " & i
    Next
    d.SketchManager.AddToDB = False
End Sub

Private Sub RectangleXY(ByVal d As SldWorks.ModelDoc2, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double)
    Dim segments As Variant
    segments = d.SketchManager.CreateCornerRectangle(x0 / 1000, y0 / 1000, 0#, x1 / 1000, y1 / 1000, 0#)
    Must IsArray(segments), "rectangle sketch"
End Sub

Private Sub CircleXY(ByVal d As SldWorks.ModelDoc2, ByVal x As Double, ByVal y As Double, ByVal r As Double)
    Dim seg As SldWorks.SketchSegment
    Set seg = d.SketchManager.CreateCircleByRadius(x / 1000, y / 1000, 0#, r / 1000)
    Must Not seg Is Nothing, "circle sketch"
End Sub



