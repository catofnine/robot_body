Attribute VB_Name = "V8PartVerification"
Option Explicit
Private Const Root As String = "E:\research\robot_body\output\solidworks_fixed_column_V8\"

Public Sub Main()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks,d As SldWorks.ModelDoc2,part As SldWorks.PartDoc
    Dim files As Collection,nm As Variant,f As String,p As String,b As Variant,e As Long,w As Long,ok As Boolean
    Dim count As Long
    Set sw=Application.SldWorks
    Set files=New Collection
    f=Dir$(Root & "Parts\V8_*.SLDPRT")
    Do While Len(f)>0
        files.Add f
        f=Dir$()
    Loop
    For Each nm In files
        p=Root & "Parts\" & CStr(nm)
        Set d=sw.GetOpenDocumentByName(p)
        If d Is Nothing Then Set d=sw.OpenDoc6(p,1,3,"",e,w)
        If d Is Nothing Then Err.Raise 4101,,"Open part error " & p & " " & e
        If StrComp(d.GetPathName,p,vbTextCompare)<>0 Then Err.Raise 4101,,"Incorrect resolved path"
        Set part=d
        ok=d.ForceRebuild3(False)
        b=part.GetBodies2(0,False)
        If IsArray(b) Then
            count=count+1
            Note "PART CHECK " & nm & " rebuilt=" & ok & " solids=" & (UBound(b)-LBound(b)+1) & " needs=" & d.Extension.NeedsRebuild2
        Else
            Note "PART CHECK ERROR " & nm & " no solid bodies"
        End If
    Next
    Note "PART CHECK COMPLETE files=" & count
    Exit Sub
Failed:
    Note "PART CHECK ERROR " & Err.Number & " " & Err.Description
End Sub

Private Sub Note(ByVal line As String)
    Dim f As Integer
    f=FreeFile
    Open Root & "Audit\SolidWorks_V8_native.txt" For Append As #f
    Print #f,line
    Close #f
End Sub

Public Sub DetailViews()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks,d As SldWorks.ModelDoc2,assy As SldWorks.AssemblyDoc
    Dim e As Long,w As Long,m As SldWorks.ModelDoc2,v As SldWorks.ModelView
    Dim u As SldWorks.MathUtility,t As SldWorks.MathTransform, nm As Variant
    Dim c As SldWorks.Component2,pin As SldWorks.Component2,selected As Boolean
    Set sw=Application.SldWorks
    Set d=sw.OpenDoc6(Root & "Dual_Column_BackToBack_V8.SLDASM",2,1,"",e,w)
    If d Is Nothing Then Err.Raise 4101,,"Cannot open V7 assembly"
    Set m=sw.ActivateDoc3(d.GetTitle,False,2,e)
    If Not m Is Nothing Then Set d=m
    Set assy=d
    d.ShowConfiguration2 "V8_Arms_Middle_Panel_Mid"
    Set v=d.ActiveView
    Set u=sw.GetMathUtility
    v.Orientation3=ViewMatrix(u,Array(1#,0#,0#,0#,1#,0#,0#,0#,1#))
    ZoomGroup d,assy,Array("V8_27_Top_Bridge_Plate-1")
    If d.SaveBMP(Root & "Screenshots\Top_Optics_V8.bmp",2400,1680) Then Note "SCREEN Top_Optics_V8 local"
    v.Orientation3=ViewMatrix(u,Array(-0.707106781186548,0.408248290463863,-0.577350269189626,-0.707106781186548,-0.408248290463863,0.577350269189626,0#,0.816496580927726,0.577350269189626))
    ZoomGroup d,assy,Array("V8_35_Tensioner_Block_L-1","V8_35_Tensioner_Block_R-1","V8_32_Root_Motor_Mount_L-1","V8_32_Root_Motor_Mount_R-1")
    If d.SaveBMP(Root & "Screenshots\Rear_Tensioner_Oblique_V8.bmp",2400,1680) Then Note "SCREEN Rear_Tensioner_Oblique_V8"
    v.Orientation3=ViewMatrix(u,Array(0.707106781186548,-0.408248290463863,0.577350269189626,0.707106781186548,0.408248290463863,-0.577350269189626,0#,0.816496580927726,0.577350269189626))
    ZoomGroup d,assy,Array("V8_06_Carrier-2","V8_12_Torso_Interface-2","V8_07_Block_Lower_Left-2")
    If d.SaveBMP(Root & "Screenshots\Carrier_Stack_V8.bmp",2400,1680) Then Note "SCREEN Carrier_Stack_V8"
    Exit Sub
Failed:
    Note "DETAIL ERROR " & Err.Number & " " & Err.Description
End Sub

Private Function ViewMatrix(ByVal u As SldWorks.MathUtility,ByVal basis As Variant) As SldWorks.MathTransform
    Dim v(15) As Double,a As Variant,i As Long
    For i=0 To 8
        v(i)=basis(i)
    Next
    v(12)=1
    a=v
    Set ViewMatrix=u.CreateTransform(a)
End Function

Private Sub ZoomGroup(ByVal d As SldWorks.ModelDoc2,ByVal assy As SldWorks.AssemblyDoc,ByVal names As Variant)
    Dim nm As Variant,c As SldWorks.Component2,selected As Boolean
    d.ClearSelection2 True
    For Each nm In names
        Set c=assy.GetComponentByName(CStr(nm))
        If Not c Is Nothing Then selected=d.Extension.SelectByID2(c.GetSelectByIDString,"COMPONENT",0,0,0,True,0,Nothing,0)
    Next
    If selected Then d.ViewZoomToSelection
    d.ClearSelection2 True
End Sub

