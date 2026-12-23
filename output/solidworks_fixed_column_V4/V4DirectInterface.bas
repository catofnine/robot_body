Attribute VB_Name = "V4DirectInterface"
Option Explicit
Private sw As SldWorks.SldWorks
Private logId As Integer
Private Const folder As String = "E:\research\robot_body\output\solidworks_fixed_column_V4"
Private Const interfaceStem As String = "12_Torso_Interface"

Public Sub BuildInterface()
    On Error GoTo Failed
    Dim d As SldWorks.ModelDoc2, openAsm As SldWorks.ModelDoc2
    Dim x As Variant, z As Variant, cfg As String
    Set sw=Application.SldWorks
    logId=FreeFile
    Open folder & "\verification_V4_DirectDraft.txt" For Append As #logId
    Set openAsm=sw.GetOpenDocumentByName(folder & "\Dual_Column_Testbed_V4.SLDASM")
    If Not openAsm Is Nothing Then
        Must Not openAsm.GetSaveFlag,"close or save the user-edited testbed first"
        sw.CloseDoc openAsm.GetTitle
    End If
    Set openAsm=sw.GetOpenDocumentByName(folder & "\Fixed_Column_V4.SLDASM")
    If Not openAsm Is Nothing Then
        Must Not openAsm.GetSaveFlag,"close or save the user-edited column first"
        sw.CloseDoc openAsm.GetTitle
    End If
    Set d=OpenModel(PartPath(interfaceStem),1,False)
    If FindFeature(d,"V4_Direct_320x24x240_Plate") Is Nothing Then
        RemoveFeature d,"V4_Quick_Change_Dowels_D8",True
        RemoveFeature d,"V4_Quick_Change_M8_Pilots",True
        RemoveFeature d,"Torso_300x24x200",False
        StartXY d
        RectangleXY d,-160,-22,160,2
        ExtrudeXY d,"V4_Direct_320x24x240_Plate",-20,240,True
        StartOnFace d,1,-22
        For Each x In Array(-47.631397,47.631397)
            For Each z In Array(-27.5,27.5)
                FaceCircle d,CDbl(x),-22,100+CDbl(z),2.1
            Next
        Next
        FaceCircle d,0,-22,155,2.1
        CutFace d,"V4_XS1305_5xM5_PCD110_Pilots",16,0
        StartOnFace d,1,-22
        FaceCircle d,-55,-22,90,2.5
        FaceCircle d,55,-22,90,2.5
        CutFace d,"V4_XS1305_Two_OEM_Locating_Pilots",8,0
        StartOnFace d,1,-22
        For Each x In Array(-130#,0#,130#)
            For Each z In Array(-90#,0#,90#)
                If x<>0 Or z<>0 Then FaceCircle d,CDbl(x),-22,100+CDbl(z),3.4
            Next
        Next
        CutFace d,"V4_ShellTray_8xM8_Perimeter_Pilots",18,0
        StartOnFace d,1,-22
        FaceCircle d,-105,-22,58,4
        FaceCircle d,105,-22,142,4
        CutFace d,"V4_ShellTray_2xD8_Dowels",12,0
    End If
    cfg=d.ConfigurationManager.ActiveConfiguration.Name
    Dim part As SldWorks.PartDoc
    Set part=d
    part.SetMaterialPropertyName2 cfg,"E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat","7075-T6 (SN)"
    MarkText d,"XS1305 interface","PCD110, 5xM5 pilots, two D5 OEM locate bores, axis along -Y at X0 and Z380 lowest."
    MarkText d,"Torso tray interface","260 by 180 perimeter, eight M8 pilot holes; two D8 locating pilot holes; effective thread, fits and hardware pending."
    CheckFeatures d
    SaveNative d
    WriteLog "V4 DIRECT COMMON PLATE COMPLETED"
    Close #logId
    Exit Sub
Failed:
    Dim note As String
    note="V4 DIRECT COMMON PLATE ERROR " & Err.Number & " " & Err.Description
    If logId>0 Then
        WriteLog note
        Close #logId
    End If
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
    Open folder & "\verification_V4_DirectDraft.txt" For Append As #logId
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

Private Sub RectangleXY(ByVal d As SldWorks.ModelDoc2, ByVal x0 As Double, ByVal y0 As Double, ByVal x1 As Double, ByVal y1 As Double)
    Dim segments As Variant
    segments = d.SketchManager.CreateCornerRectangle(x0 / 1000, y0 / 1000, 0#, x1 / 1000, y1 / 1000, 0#)
    Must IsArray(segments), "rectangle sketch"
End Sub

Private Sub MarkText(ByVal d As SldWorks.ModelDoc2, ByVal name As String, ByVal content As String)
    Dim n As Long
    n=d.Extension.CustomPropertyManager("").Add3(name,30,content,2)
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