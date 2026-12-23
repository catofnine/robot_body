Attribute VB_Name = "P0Bridge"
Option Explicit
Private Const job As String = "E:\research\robot_body\output\V8_Manufacturing_Release\Drawings\P0\" 
Private Const target As String = "Dual_Column_BackToBack_V8_4Gusset.SLDASM"
Private sw As SldWorks.SldWorks
Private phase As String
Private Const BRIDGE As String = "E:\research\robot_body\mcp_server\mcp_bridge\"
Private Const STAGING As String = "E:\research\robot_body\output\V8_Manufacturing_Release\_staging\"
Private Declare PtrSafe Sub Sleep Lib "kernel32" (ByVal milliseconds As Long)
Private Const folder As String = "E:\research\robot_body\mcp_server\mcp_bridge\"
Private running As Boolean
Public Sub ListenP0()
    If running Then Exit Sub

    TraceP "READY P0Bridge"
    Dim fs As Object, pulse As Object, nextPulse As Date
    Set fs = CreateObject("Scripting.FileSystemObject")
    On Error GoTo Finish
    running = True
    Do While running And Not fs.FileExists(job & "Audit\release_end.flag")
        DoEvents
        If fs.FileExists(folder & "stop.flag") Then Exit Do
        If Now >= nextPulse Then
            Set pulse = fs.CreateTextFile(folder & "outbox\listener.alive", True)
            pulse.WriteLine CStr(Now)
            pulse.Close
            nextPulse = DateAdd("s", 1, Now)
        End If
        If fs.FileExists(folder & "inbox\task.json") Then
            If Not fs.FileExists(folder & "inbox\processing.json") Then DispatchFour
        End If
        Sleep 200
    Loop
Finish:
    running = False
    On Error Resume Next
    If fs.FileExists(folder & "outbox\listener.alive") Then fs.DeleteFile folder & "outbox\listener.alive"
    TraceP "STOP P0Bridge"
End Sub
Private Sub DispatchFour()
    On Error GoTo Failed
    Dim fso As Object, pattern As Object, matches As Object
    Dim pending As String, processing As String, taskId As String, operation As String, payload As String
    Dim exportPath As String, warnings As Long, claimed As Boolean, h As Integer
    pending = BRIDGE & "inbox\task.json"
    processing = BRIDGE & "inbox\processing.json"
    Set fso = CreateObject("Scripting.FileSystemObject")
    If Not fso.FileExists(pending) Then Exit Sub
    If fso.FileExists(processing) Then Exit Sub
    AssertLocalTree fso, pending
    Name pending As processing
    claimed = True
    h = FreeFile
    Open processing For Input Access Read As #h
    If LOF(h) > 4096 Then
        Close #h
        Err.Raise 4401, , "Bridge request too large"
    End If
    payload = Input$(LOF(h), h)
    Close #h
    Set pattern = CreateObject("VBScript.RegExp")
    pattern.Pattern = "^\s*\{\s*""id""\s*:\s*""([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})""\s*,\s*""operation""\s*:\s*""(assembly_status|rebuild|export_step|switch_configuration|run_macro|run_v8_modal)""(\s*,\s*""configuration""\s*:\s*""([A-Za-z0-9_-]+)"")?(\s*,\s*""macro""\s*:\s*""([A-Za-z0-9_-]+\.swp)""\s*,\s*""module""\s*:\s*""([A-Za-z][A-Za-z0-9_]*)""\s*,\s*""procedure""\s*:\s*""([A-Za-z][A-Za-z0-9_]*)"")?\s*\}\s*$"
    Set matches = pattern.Execute(payload)
    If matches.Count <> 1 Then Err.Raise 4401, , "Invalid bridge request format"
    taskId = matches(0).SubMatches(0)
    operation = matches(0).SubMatches(1)
    Set sw=Application.SldWorks
    Dim fsDoc As Object, activePath As String
    phase="receive"
    If operation <> "assembly_status" Then
        Check operation="run_macro" And matches(0).SubMatches(5)="McpBridgeDispatcher.swp" And matches(0).SubMatches(6)="P0Bridge", "Only P0Bridge"
        Select Case CStr(matches(0).SubMatches(7))
        Case "InspectParts"
            ScanAll
        Case "DrawParts"
            RenderAll
        Case Else
            Err.Raise 4201, , "Unknown procedure"
        End Select
    End If
    Set fsDoc=sw.ActiveDoc
    If Not fsDoc Is Nothing Then activePath=fsDoc.GetPathName()
    Publish fso, Header(taskId,operation,"ok") & ",""listener"":""P0Bridge"",""document_path"":" & JsonString(activePath) & ",""phase"":" & JsonString(phase) & "}"
    fso.DeleteFile processing
    Exit Sub
Failed:
    Dim message As String
    message = phase & " " & Err.Number & " " & Err.Description
    If claimed Then
        On Error Resume Next
        Err.Clear
        Publish fso, Header(taskId, operation, "error") & ",""message"":" & JsonString(message) & "}"
        If Err.Number = 0 Then fso.DeleteFile processing
    End If
End Sub

Private Sub AssertLocalTree(ByVal fso As Object, ByVal filePath As String)
    Dim folder As Object, parent As String
    If fso.FileExists(filePath) Then
        If (fso.GetFile(filePath).Attributes And 1024) <> 0 Then Err.Raise 4401, , "Reparse-point files are unsupported"
    End If
    parent = fso.GetParentFolderName(filePath)
    Do While Len(parent) > 0
        Set folder = fso.GetFolder(parent)
        If (folder.Attributes And 1024) <> 0 Then Err.Raise 4401, , "Redirected directories are unsupported"
        parent = fso.GetParentFolderName(folder.Path)
    Loop
End Sub

Private Function Header(ByVal taskId As String, ByVal operation As String, ByVal state As String) As String
    Header = "{""id"":" & JsonString(taskId) & ",""operation"":" & JsonString(operation) & ",""state"":" & JsonString(state)
End Function

Private Function JsonString(ByVal value As String) As String
    Dim i As Long, c As String, code As Long, encoded As String
    For i = 1 To Len(value)
        c = Mid$(value, i, 1)
        code = AscW(c) And &HFFFF&
        Select Case code
            Case 34, 92: encoded = encoded & Chr$(92) & c
            Case 32 To 126: encoded = encoded & c
            Case Else: encoded = encoded & "\u" & Right$("0000" & Hex$(code), 4)
        End Select
    Next
    JsonString = Chr$(34) & encoded & Chr$(34)
End Function

Private Sub Publish(ByVal fso As Object, ByVal payload As String)
    Dim h As Integer, temporary As String, destination As String
    temporary = BRIDGE & "outbox\result.tmp"
    destination = BRIDGE & "outbox\result.json"
    AssertLocalTree fso, temporary
    AssertLocalTree fso, destination
    h = FreeFile
    Open temporary For Output Access Write As #h
    Print #h, payload
    Close #h
    If fso.FileExists(destination) Then fso.DeleteFile destination
    Name temporary As destination
End Sub


Private Function PNames() As Variant
 PNames=Array("V8_01_Unified_Base","V8_02_Column_L","V8_02_Column_R","V8_13_Unified_Flange_RevA","V8_15_Outer_Gusset_FrontL","V8_15_Outer_Gusset_FrontR","V8_15_Outer_Gusset_RearL","V8_15_Outer_Gusset_RearR","V8_27_Top_Bridge_Plate")
End Function

Private Sub TraceP(ByVal msg As String)
    Dim h As Integer
    h=FreeFile
    Open job & "Audit\listener.log" For Append As #h
    Print #h, Now & " " & msg
    Close #h
End Sub
Private Sub Check(ByVal ok As Boolean, ByVal reason As String)
    If ok=False Then Err.Raise 4202, , reason
End Sub
Private Function nums(ByVal a As Variant) As String
    Dim i As Long
    For i=LBound(a) To UBound(a)
        nums=nums & "|" & Trim$(Str$(CDbl(a(i))))
    Next i
End Function
Private Function GetPart(ByVal stem As String) As Object
    Dim p As String, e As Long, w As Long, m As Object, fs As Object
    p=STAGING & "Parts_4G\" & stem & ".SLDPRT"
    Set fs=CreateObject("Scripting.FileSystemObject")
    AssertLocalTree fs,p
    Set m=sw.GetOpenDocumentByName(p)
    If m Is Nothing Then Set m=sw.OpenDoc6(p,1,3,"",e,w)
    Check Not m Is Nothing,"Part not available " & stem & " " & e
    Check LCase$(m.GetPathName())=LCase$(p),"Wrong source"
    Set GetPart=m
End Function
Private Sub ScanAll()
    Dim m As Object, comp As Object, it As Variant, h As Integer, a As Variant, nm As Variant, oldAP As Long, msg As String
    phase="Check assembly"
    Set m=sw.GetOpenDocumentByName(STAGING & target)
    If m Is Nothing Then Set m=sw.ActiveDoc
    Check LCase$(m.GetPathName)=LCase$(STAGING & target),"Open approved assembly first"
    a=m.GetComponents(False)
    h=FreeFile
    Open job & "Audit\pose.txt" For Output As #h
    For Each it In a
        Set comp=it
        If comp.IsSuppressed=False Then
            Check InStr(1,comp.GetPathName,STAGING & "Parts_4G\",vbTextCompare)=1,"Unexpected dependency"
            Print #h, comp.GetPathName & nums(comp.Transform2.ArrayData)
        End If
    Next it
    Close #h
    oldAP=sw.GetUserPreferenceIntegerValue(75)
    On Error GoTo fixAP
    sw.SetUserPreferenceIntegerValue 75,214
    For Each nm In PNames()
        phase="Scan " & nm
        TraceP phase
        ScanOne CStr(nm)
    Next nm
    sw.SetUserPreferenceIntegerValue 75,oldAP
    phase="Scan completed"
    Exit Sub
fixAP:
    msg=Err.Description
    sw.SetUserPreferenceIntegerValue 75,oldAP
    Err.Raise 4250, , msg
End Sub
Private Sub ScanOne(ByVal stem As String)
    Dim m As Object, b As Object, g As Object, it As Variant, ed As Variant, bs As Variant, es As Variant
    Dim h As Integer, cv As Object, lim As Variant, pr As Variant, msg As String, e As Long, w As Long, ok As Boolean
    Dim f As Object, sf As Object, fac As Variant, ff As Variant, cp As Variant, path As String, active As Object
    Set m=GetPart(stem)
    h=FreeFile
    Open job & "Audit\" & stem & ".brep.txt" For Output As #h
    On Error GoTo oops
    bs=m.GetBodies2(0,False)
    For Each it In bs
        Set b=it
        pr=b.GetMassProperties(1#)
        Print #h, "VOL|" & Trim$(Str$(pr(3)*1000000000#))
        es=b.GetEdges
        For Each ed In es
            Set g=ed
            Set cv=g.GetCurve
            If Not cv Is Nothing Then
                lim=g.GetCurveParams2
                If cv.IsLine Then
                    Print #h, "L" & nums(lim)
                ElseIf cv.IsCircle Then
                    cp=cv.CircleParams
                    Print #h, "C" & nums(cp) & nums(lim) & nums(cv.Evaluate2((lim(6)+lim(7))/2#,0))
                Else
                    Print #h, "OTHER" & nums(lim)
                End If
            End If
        Next ed
        fac=b.GetFaces
        For Each ff In fac
            Set f=ff
            Set sf=f.GetSurface
            If sf.IsCylinder Then Print #h, "CY" & nums(sf.CylinderParams) & nums(f.GetBox)
            If sf.IsCone Then Print #h, "CO" & nums(sf.ConeParams) & nums(f.GetBox)
        Next ff
    Next it
    Close #h
doExport:
    On Error Resume Next
    Set active=sw.ActivateDoc3(m.GetTitle,False,2,e)
    If active Is Nothing Then Set active=sw.OpenDoc6(m.GetPathName,1,3,"",e,w)
    If Not active Is Nothing Then
        If LCase$(active.GetPathName)=LCase$(m.GetPathName) Then
            path=job & "Audit\" & stem & ".step"
            ok=m.Extension.SaveAs(path,0,3,Nothing,e,w)
            TraceP stem & " derived STEP " & ok & " e=" & e & " w=" & w & " " & Err.Description
        End If
    End If
    Exit Sub
oops:
    msg=Err.Number & " " & Err.Description
    Close #h
    TraceP "Edge scan " & msg
    Resume doExport
End Sub
Private Function PlanText(ByVal nm As String) As String
    Dim stm As Object
    Set stm=CreateObject("ADODB.Stream")
    stm.Type=2
    stm.Charset="utf-8"
    stm.Open
    stm.LoadFromFile job & "Audit\" & nm & ".plan"
    PlanText=Replace(stm.ReadText, vbCr,"")
    stm.Close
End Function
Private Sub RenderAll()
    Dim nm As Variant, fs As Object
    Set fs=CreateObject("Scripting.FileSystemObject")
    For Each nm In PNames()
        If fs.FileExists(job & "Audit\" & nm & ".plan") Then
            phase="Drawing " & nm
            TraceP phase
            RenderOne CStr(nm)
        End If
    Next nm
    phase="Render completed"
End Sub
Private Function mm(ByVal v As String) As Double
    mm=Val(v)/1000#
End Function
Private Sub DrawViewP(ByVal d As Object, ByVal p As String, ByVal a As Variant)
    Dim v As Object, xy As Variant, box As Variant, x As Double, y As Double
    x=mm(a(2)): y=mm(a(3))
    Set v=d.CreateDrawViewFromModelView3(p,a(1),x,y,0#)
    Check Not v Is Nothing,"No view " & a(1)
    v.UseSheetScale=False
    v.ScaleDecimal=Val(a(4))
    If Val(a(5))<>0 Then v.Angle=Val(a(5))*Atn(1#)/45#
    d.EditRebuild3
    box=v.GetOutline
    xy=v.Position
    xy(0)=xy(0)+x-(box(0)+box(2))/2#
    xy(1)=xy(1)+y-(box(1)+box(3))/2#
    v.Position=xy
    TraceP a(1) & " scale " & v.ScaleDecimal & " box " & nums(v.GetOutline)
End Sub
Private Sub PutTextP(ByVal d As Object, ByVal a As Variant)
    Dim note As Object, ann As Object, fmt As Object, res As Boolean
    d.ClearSelection2 True
    Set note=d.InsertNote(CStr(a(4)))
    Set ann=note.GetAnnotation
    Set fmt=ann.GetTextFormat(0)
    fmt.CharHeight=mm(a(3))
    fmt.TypeFaceName="Microsoft YaHei"
    res=ann.SetTextFormat(0,False,fmt)
    res=ann.SetPosition2(mm(a(1)),mm(a(2))+mm(a(3)),0#)
End Sub
Private Sub SaveP(ByVal d As Object, ByVal path As String)
    Dim e As Long, w As Long, ok As Boolean, fs As Object
    Set fs=CreateObject("Scripting.FileSystemObject")
    AssertLocalTree fs,path
    ok=d.Extension.SaveAs(path,0,3,Nothing,e,w)
    TraceP path & " saved=" & ok & " e=" & e & " w=" & w
    Check ok,"Save failed " & e & " " & path
End Sub
Private Sub RenderOne(ByVal stem As String)
    Dim d As Object, sh As Object, m As Object, p As String, lines As Variant, a As Variant, row As Variant
    Dim paper As Long, paperW As Double, paperH As Double, den As Double, t As String, ok As Boolean
    Dim sk As Object, seg As Object, info As Variant, outputName As String, cnt As Long, i As Long
    On Error GoTo fatal
    Set m=GetPart(stem)
    p=m.GetPathName
    lines=Split(PlanText(stem),vbLf)
    a=Split(lines(0),"|")
    paper=11-Val(a(1)): paperW=mm(a(2)): paperH=mm(a(3)): den=Val(a(4))
    Check paper>=8 And paper<=10,"A1-A3 only"
    t="C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2024\templates\gb_a" & (11-paper) & ".drwdot"
    Set d=sw.NewDocument(t,paper,paperW,paperH)
    Check Not d Is Nothing,"Template " & t
    Set sh=d.GetCurrentSheet
    On Error Resume Next
    ok=d.SetupSheet5(sh.GetName,paper,13,1#,den,True,"",paperW,paperH,"",True)
    sh.SetTemplateName ""
    sh.SetProperties2 paper,13,1#,den,True,paperW,paperH,False
    d.SetUnits 0,0,0,3,False
    TraceP "sheet " & ok & " " & Err.Description
    Err.Clear
    On Error GoTo fatal
    info=sh.GetProperties2
    TraceP "props " & info(4) & " " & info(5) & " " & info(6)
    Check info(4)<>0,"First angle required"
    Set sk=d.SketchManager
    For i=1 To UBound(lines)
        row=lines(i)
        If Len(row)>1 Then
            a=Split(row,"|")
            On Error Resume Next
            Err.Clear
            Select Case a(0)
            Case "V"
                DrawViewP d,p,a
            Case "S"
                d.ActivateView ""
                d.ClearSelection2 True
                sk.AddToDB=True
                sk.DisplayWhenAdded=False
            Case "L"
                Set seg=sk.CreateLine(mm(a(1)),mm(a(2)),0#,mm(a(3)),mm(a(4)),0#)
            Case "C"
                Set seg=sk.CreateCircleByRadius(mm(a(1)),mm(a(2)),0#,mm(a(3)))
            Case "N"
                sk.DisplayWhenAdded=True
                sk.AddToDB=False
                d.ActivateView ""
            Case "T"
                PutTextP d,a
            End Select
            If Err.Number<>0 Then
                cnt=cnt+1
                If cnt<8 Then TraceP "Error " & i & " " & Err.Number & " " & Err.Description
            End If
            On Error GoTo fatal
        End If
    Next i
    TraceP "errors " & cnt
    d.ClearSelection2 True
    d.EditRebuild3
    d.ViewZoomtofit2
    outputName=stem & "_SW"
    SaveP d,job & "SLDDRW\" & outputName & ".SLDDRW"
    SaveP d,job & "DWG\" & outputName & ".dwg"
    SaveP d,job & "Audit\" & outputName & ".pdf"
    sw.CloseDoc d.GetTitle
    Exit Sub
fatal:
    TraceP "FATAL " & stem & " " & Err.Number & " " & Err.Description
    On Error Resume Next
    If Not d Is Nothing Then
        If d.GetType=3 Then sw.CloseDoc d.GetTitle
    End If
End Sub
