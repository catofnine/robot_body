Attribute VB_Name = "V6ProbeReview"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V6\"
Private sw As SldWorks.SldWorks
Private doc As SldWorks.ModelDoc2
Private assy As SldWorks.AssemblyDoc
Private stage As String
Private trackNames(2) As String
Private limitNames(2) As String
Private checkPose As Object


Public Sub Main()
    On Error GoTo Failure
    Dim f As String,e As Long,w As Long,group As Long,tgt As Variant,delta As Double
    Dim v As Variant,a As Variant,i As Long,goal(15) As Double,t As SldWorks.MathTransform,u As SldWorks.MathUtility
    Dim c As SldWorks.Component2,driver As SldWorks.DragOperator,ok As Boolean,before As Double
    Set sw=Application.SldWorks
    f=root & "Audit\V6_Motion_Probe.SLDASM"
    If Len(Dir$(f))=0 Then FileCopy root & "Dual_Column_BackToBack_V6.SLDASM",f
    Set doc=sw.OpenDoc6(f,2,3,"V6_Interactive_Travel",e,w)
    Ensure Not doc Is Nothing,"motion probe could not open"
    Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)
    Set assy=doc
    GoToConfig "V6_Interactive_Travel"
    assy.EditAssembly
    Set u=sw.GetMathUtility
    For group=0 To 2
        If group=2 Then
            Set c=assy.GetComponentByName("V6_29_Panel_Carriage-1")
            a=Array(0.8,0.64,1.16)
        Else
            Set c=assy.GetComponentByName("V6_06_Carrier-" & (group+1))
            a=Array(0.2,-0.01,0.61)
        End If
        For Each tgt In a
            Set t=c.Transform2
            v=t.ArrayData
            before=v(11)
            For i=0 To 15
                goal(i)=v(i)
            Next
            goal(11)=CDbl(tgt)
            v=goal
            Set t=u.CreateTransform(v)
            ok=c.SetTransformAndSolve2(t)
            Set t=c.Transform2
            v=t.ArrayData
            Note "PROBE DEFAULT SOLVE group=" & group & " target_mm=" & tgt*1000 & " before_mm=" & before*1000 & " actual_mm=" & v(11)*1000 & " result=" & ok
            If Abs(v(11)-before)<0.000001 Then
                Set driver=assy.GetDragOperator
                ok=driver.AddComponent(c,False)
                driver.UseAbsoluteTransform=False
                driver.TransformType=0
                driver.DragMode=0
                If ok Then ok=driver.BeginDrag
                If ok Then
                    Set t=Matrix(0,0,CDbl(tgt)-before)
                    ok=driver.Drag(t)
                    driver.EndDrag
                End If
                Set t=c.Transform2
                v=t.ArrayData
                Note "PROBE DEFAULT DRAG group=" & group & " target_mm=" & tgt*1000 & " actual_mm=" & v(11)*1000 & " result=" & ok
            End If
        Next
    Next
    GoToConfig "V6_Arms_Highest_Panel_Top"
    ViewShot "Rear_Panel_V6",Array(-1#,0#,0#,0#,0#,1#,0#,1#,0#)
    Dim nm As Variant,selected As Boolean
    doc.ClearSelection2 True
    For Each nm In Array("V6_28_Rear_Slide_Track_L-1","V6_28_Rear_Slide_Track_R-1","V6_30_Control_Panel-1")
        Set c=assy.GetComponentByName(CStr(nm))
        If Not c Is Nothing Then selected=doc.Extension.SelectByID2(c.GetSelectByIDString,"COMPONENT",0,0,0,True,0,Nothing,0)
    Next
    If selected Then doc.ViewZoomToSelection
    doc.ClearSelection2 True
    If doc.SaveBMP(root & "Screenshots\Rear_Slot_Detail_V6.bmp",2400,1680) Then Note "SCREEN Rear_Slot_Detail_V6 selection zoom"
    sw.CloseDoc doc.GetTitle
    Note "PROBE CLOSED WITHOUT SAVE"
    Exit Sub
Failure:
    Note "PROBE ERROR " & Err.Number & " " & Err.Description
End Sub


Private Sub ViewShot(ByVal stem As String,ByVal rot As Variant)
    Dim view As SldWorks.ModelView,u As SldWorks.MathUtility,t As SldWorks.MathTransform
    Dim matrix(15) As Double,data As Variant,i As Long
    For i=0 To 8
        matrix(i)=rot(i)
    Next
    matrix(12)=1
    data=matrix
    Set u=sw.GetMathUtility
    Set t=u.CreateTransform(data)
    Set view=doc.ActiveView
    view.Orientation3=t
    doc.ViewZoomtofit2
    If doc.SaveBMP(root & "Screenshots\" & stem & ".bmp",2400,1680) Then Note "SCREEN " & stem
End Sub

Private Function Matrix(ByVal x As Double, ByVal y As Double, ByVal z As Double) As SldWorks.MathTransform
    Dim v(15) As Double, data As Variant, u As SldWorks.MathUtility
    v(0)=1: v(4)=1: v(8)=1: v(9)=x: v(10)=y: v(11)=z: v(12)=1
    data=v
    Set u=sw.GetMathUtility
    Set Matrix=u.CreateTransform(data)
End Function

Private Sub GoToConfig(ByVal name As String)
    Dim c As SldWorks.Configuration
    Set c=doc.ConfigurationManager.ActiveConfiguration
    If c.Name<>name Then doc.ShowConfiguration2 name
    Set c=doc.ConfigurationManager.ActiveConfiguration
    Ensure c.Name=name,"Failed configuration activation " & name
    assy.ResolveAllLightWeightComponents False
End Sub



Private Sub Ensure(ByVal yes As Boolean, ByVal reason As String)
    If yes = False Then Err.Raise 4101,,reason
End Sub

Private Sub Note(ByVal line As String)
    Dim f As Integer
    If Len(root)=0 Then Exit Sub
    f=FreeFile
    Open root & "Audit\SolidWorks_V6_native.txt" For Append As #f
    Print #f,line
    Close #f
End Sub








