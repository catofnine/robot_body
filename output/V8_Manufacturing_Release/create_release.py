from pathlib import Path as P
p=P('../solidworks_fixed_column_V8_FEA/FourGusset_Check/FGAudit.bas')
s=p.read_text('ascii').replace('"FGAudit"','"FGRelease"')
def cut(x,y):
 global s
 i=s.index(x);j=s.index(y,i);s=s[:i]+s[j:]
cut('Private Sub StartCases','Private Sub CheckDeps')
cut('Private Sub ExecuteCase','Private Function Exists')
cut('Private Sub ExportStep','Private Function Header')
cut('Private Sub CheckClosedRefs','Private Function IsSidePart')
cut('        Case "StartCases"','        Case "FreezeFour"')
cut('Private Sub CheckFour','Private Sub FreezeFour')
s=s[:s.index('Private Sub StaticGravity')]
s=s.replace('Public Sub ListenFour()', 'Public Sub ListenRelease()')
s=s.replace('    If running Then Exit Sub','    If running Then Exit Sub\n    manufacturing=True\n    Log "READY FGRelease"')
s=s.replace('job & "return_listener.txt"','STAGING & "Audit\\release_end.flag"')
s=s.replace('    Check Not doc Is Nothing, "No active document"', '''    If doc Is Nothing And operation="assembly_status" Then
        Publish fso, Header(taskId,operation,"ok") & ",""listener"":""FGRelease"",""document_path"":""""}"
        fso.DeleteFile processing
        Exit Sub
    End If
    Check Not doc Is Nothing, "No active document"''')
s=s.replace('        & ",""solidworks_revision"":"','        & ",""listener"":""FGRelease""" _\n        & ",""solidworks_revision"":"')
s=s.replace('STAGING & "Parts\\" & leaf','STAGING & "Parts_4G\\" & leaf')
i=s.index('    Set doc = sw.ActiveDoc',s.index('Private Sub FreezeFour'))
j=s.index('    Dim tmp As String',i)
s=s[:i]+'''    Set doc=sw.ActiveDoc
    If Not doc Is Nothing Then
        If StrComp(doc.GetPathName,dst,vbTextCompare)=0 Then GoTo InspectSaved
        Err.Raise 4201, , "Please start with empty session, no documents will be closed"
    End If
    Check sw.GetDocumentCount=0,"Other files loaded"
'''+s[j:]
s=s.replace('        CheckDeps tmp,STAGING','''        CheckDeps tmp,STAGING
        RedirectParts tmp,fs
        VerifyLinks tmp,fs''')
s=s.replace('    CheckDeps dst, STAGING','    CheckDeps dst, STAGING\n    VerifyLinks dst,fs')
s=s.replace('        AssertIsolatedAssembly fs, doc\n        Set assy = doc','''        AssertIsolatedAssembly fs, doc
        For Each v In assy.GetComponents(False)
            Set c=v
            Check InStr(1,c.GetPathName(),STAGING & "Parts_4G\\",vbTextCompare)=1,"Wrong loaded part"
        Next
        Set assy=doc''')
s=s.replace('    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"','    Check StrComp(doc.GetPathName,dst,vbTextCompare)=0,"Destination not active"\n    Check StrComp(sw.ActiveDoc.GetPathName,dst,vbTextCompare)=0,"Not active after reopen"')
s+=r"""
Private Sub RedirectParts(ByVal path As String, ByVal fs As Object)
    Dim refs As Variant, i As Long, src As String, dst As String, rc As Boolean
    refs=sw.GetDocumentDependencies2(path,False,False,False)
    Check IsArray(refs),"Source references missing"
    For i=LBound(refs)+1 To UBound(refs) Step 2
        src=CStr(refs(i))
        dst=STAGING & "Parts_4G\" & fs.GetFileName(src)
        AssertWorkFile fs,dst,STAGING
        If StrComp(src,dst,vbTextCompare)<>0 Then
            Check StrComp(src,STAGING & "Parts\" & fs.GetFileName(src),vbTextCompare)=0,"Unrecognized source"
            rc=sw.ReplaceReferencedDocument(path,src,dst)
            Log "LINK " & src & " -> " & dst & " rc=" & CInt(rc)
        End If
    Next
End Sub

Private Sub VerifyLinks(ByVal path As String, ByVal fs As Object)
    Dim refs As Variant, i As Long, src As String, names As Object
    Set names=CreateObject("Scripting.Dictionary")
    names.CompareMode=1
    refs=sw.GetDocumentDependencies2(path,False,False,False)
    Check IsArray(refs),"Missing references"
    For i=LBound(refs)+1 To UBound(refs) Step 2
        src=CStr(refs(i))
        AssertWorkFile fs,src,STAGING
        Check StrComp(src,STAGING & "Parts_4G\" & fs.GetFileName(src),vbTextCompare)=0,"Wrong part " & src
        names(src)=True
    Next
    Check names.Count=62,"Expected 62 links"
    Log "LINKS 62 " & path
End Sub
"""
s=s.replace('    If fs.FileExists(STAGING & "Audit\\release_end.flag") Then McpInbox.StartListening','    Log "STOP FGRelease"')
P('_staging/FGRelease.bas').write_text(s,'ascii')
