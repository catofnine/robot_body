Private Sub StartCases()
    Dim e As Long, w As Long, c As SldWorks.Component2, obj As Variant, n As Long, i As Long, old As Long, ok As Boolean, file As String
    Set sw = Application.SldWorks
    Set doc = sw.ActiveDoc
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName, STAGING & baseFile, vbTextCompare) = 0 Then
            Check Exists(job & "close_authorized.txt"), "Close authorization required"
            Check doc.GetReadOnlyState, "Expected read-only staging"
            sw.CloseDoc doc.GetTitle
            Set doc = Nothing
        End If
    End If
    If doc Is Nothing Then
        Check sw.GetDocumentCount = 0, "Other documents open"
        CheckDeps root & baseFile, root
        Set doc = sw.OpenDoc6(root & baseFile, 2, 3, "V8_FEA_Idealized", e, w)
        Log "OPEN e=" & e & " w=" & w
        Check e = 0 And Not doc Is Nothing, "FEA open failed"
    End If
    Check StrComp(doc.GetPathName, root & baseFile, vbTextCompare) = 0, "Wrong FEA doc"
    Set assy = doc
    Check doc.ShowConfiguration2("V8_FEA_Idealized"), "FEA config"
    assy.ResolveAllLightWeightComponents False
    For Each obj In assy.GetComponents(False)
        Set c = obj
        Check InStr(1, c.GetPathName, root & "Parts\", vbTextCompare) = 1, "External component"
        If IsSidePart(CreateObject("Scripting.FileSystemObject"), c) Then
            If Not c.IsSuppressed Then e = c.SetSuppression2(0)
            Check c.IsSuppressed, "Side suppression failed"
            n = n + 1
        End If
    Next
    Check n = 2, "Expected both side gussets"
    Check doc.ForceRebuild3(False), "Rebuild error"
    Check doc.Extension.NeedsRebuild2 = 0, "Rebuild pending"
    CheckFour
    file = job & "Idealized_4G.step"
    If Not Exists(file) Then
        ExportStep sw, doc, file, w
        Log "STEP warnings=" & w
    End If
    For i = 1 To 4
        ExecuteCase i, False
    Next
    Log "ALL FOUR SOLVED"
End Sub

Private Sub CheckDeps(ByVal path As String, ByVal folder As String)
    Dim deps As Variant, i As Long, fs As Object
    Set fs = CreateObject("Scripting.FileSystemObject")
    AssertWorkFile fs, path, folder
    deps = sw.GetDocumentDependencies2(path, False, False, False)
    Check IsArray(deps), "Cannot enumerate references"
    For i = LBound(deps) + 1 To UBound(deps) Step 2
        AssertWorkFile fs, CStr(deps(i)), folder
    Next
End Sub

Private Sub CheckFour()
    Dim obj As Variant, c As SldWorks.Component2, n As Long, g As Long
    Check doc.ConfigurationManager.ActiveConfiguration.Name = "V8_FEA_Idealized", "Incorrect FE configuration"
    For Each obj In assy.GetComponents(False)
        Set c = obj
        If Not c.IsSuppressed Then
            Check InStr(c.Name2,"Gusset_Side") = 0, "Side active"
            If InStr(c.Name2,"V8_15_") = 1 Then g = g + 1
            n = n + 1
        End If
    Next
    Log "GEOMETRY active=" & n & " gussets=" & g
    Check n = 45 And g = 4, "Unexpected component counts"
End Sub

Private Sub FreezeFour()
    Dim src As String, dst As String, report As String, fs As Object, c As Object, v As Variant, cfg As Variant
    Dim e As Long, w As Long, n As Long, h As Integer, summary As String, hits As Long, ok As Boolean
    Dim reason As String
    On Error GoTo Failed
    Set sw = Application.SldWorks
    Check Exists(job & "gates_passed.txt"), "FEA gates not passed"
    Set fs = CreateObject("Scripting.FileSystemObject")
    src = STAGING & baseFile
    dst = STAGING & "Dual_Column_BackToBack_V8_4Gusset.SLDASM"
    report = "E:\research\robot_body\output\V8_Manufacturing_Release\Audit\Interference_V8_4Gusset.txt"
    AssertLocalTree fs, report
    AssertLocalTree fs, dst
    Set doc = sw.ActiveDoc
    If Not doc Is Nothing Then
        Check StrComp(doc.GetPathName, root & baseFile, vbTextCompare) = 0, "Unexpected open document"
        Check doc.GetReadOnlyState, "Expected read-only FE"
        Set study = Nothing
        Set loads = Nothing
        Set manager = Nothing
        Set assy = Nothing
        sw.CloseDoc doc.GetTitle
        Set doc = Nothing
    End If
    Check sw.GetDocumentCount = 0, "Other documents still loaded"
    CheckDeps src, STAGING
    If Not Exists(dst) Then
        Set doc = sw.OpenDoc6(src,2,3,"V8_Arms_Middle_Panel_Mid",e,w)
        Check e=0 And Not doc Is Nothing, "Open original failed"
        AssertIsolatedAssembly fs, doc
        Set assy = doc
        For Each cfg In doc.GetConfigurationNames
            Check doc.ShowConfiguration2(CStr(cfg)), "Failed to switch"
            assy.ResolveAllLightWeightComponents False
            n=0
            For Each v In assy.GetComponents(False)
                Set c=v
                If IsSidePart(fs,c) Then
                    e=c.SetSuppression2(0)
                    Check c.IsSuppressed,"Suppression failed"
                    n=n+1
                End If
            Next
            Check n=2, "Missing side"
            Check doc.ForceRebuild3(False), "Rebuild failed"
        Next
        Check doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid"), "Final config"
        doc.ClearSelection2 True
        ok=doc.Extension.SaveAs(dst,0,3,Nothing,e,w)
        Check ok And e=0, "SaveAs copy error " & e
        sw.CloseDoc doc.GetTitle
        Set doc=Nothing
    End If
    CheckDeps dst, STAGING
    Set doc=sw.OpenDoc6(dst,2,3,"V8_Arms_Middle_Panel_Mid",e,w)
    Check Not doc Is Nothing And e=0,"Reopen failed"
    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"
    Set assy=doc
    h=FreeFile
    Open report For Append As #h
    Print #h,"REOPEN " & dst & " e=" & e & " w=" & w & " " & Now
    For Each cfg In Array("V8_Arms_Lowest_Panel_Mid","V8_Arms_Middle_Panel_Mid","V8_Arms_Highest_Panel_Top","V8_Interactive_Travel")
        Check doc.ShowConfiguration2(CStr(cfg)), "Reopen switch"
        assy.ResolveAllLightWeightComponents False
        hits=hits+AuditPose(fs,doc,h,CStr(cfg),1,summary)
    Next
    Print #h,"COMPLETE hits=" & hits & " warnings=" & w
    Close #h
    h=0
    Check hits=0 And w=0, "Review saved assembly"
    Check doc.ShowConfiguration2("V8_Arms_Middle_Panel_Mid"), "Final config"
    Exit Sub
Failed:
    reason=Err.Description
    If h<>0 Then Close #h
    Err.Raise 4201, , reason
End Sub
