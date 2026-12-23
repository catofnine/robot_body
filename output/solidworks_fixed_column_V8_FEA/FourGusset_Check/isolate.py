from pathlib import Path as P
import shutil
a=P('FourReview.bas')
s=a.read_text('ascii')
assert 'close_authorized' in s
P('Parts').mkdir(exist_ok=True)
for p in P('../Parts').glob('*.SLDPRT'):
 if not p.name.startswith('~'):shutil.copyfile(p,'Parts/'+p.stem+'_FG.SLDPRT')
dst='FG_Review.SLDASM'
if not P(dst).exists():shutil.copyfile('../Dual_Column_BackToBack_V8.SLDASM',dst)
i=s.index('            Check Exists(job & "close_authorized')
j=s.index('        Log "OPEN',i)
s=s[:i]+r'''            Set doc = Nothing
        End If
    End If
    If doc Is Nothing Then
        Dim ap As String, refs As Variant, target As String, src As String, fs As Object
        ap=job & "FG_Review.SLDASM"
        Set fs=CreateObject("Scripting.FileSystemObject")
        CheckDeps ap, root
        refs=sw.GetDocumentDependencies2(ap,False,False,False)
        For i=LBound(refs)+1 To UBound(refs) Step 2
            src=CStr(refs(i))
            If InStr(1,src,root & "Parts\",vbTextCompare)=1 Then
                target=job & "Parts\" & fs.GetBaseName(src) & "_FG.SLDPRT"
                AssertWorkFile fs,target,root
                Check sw.ReplaceReferencedDocument(ap,src,target),"Redirect failed " & src
            End If
        Next
        refs=sw.GetDocumentDependencies2(ap,False,False,False)
        For i=LBound(refs)+1 To UBound(refs) Step 2
            Check InStr(1,CStr(refs(i)),job & "Parts\",vbTextCompare)=1,"Wrong clone ref " & refs(i)
        Next
        Log "CLONE refs=" & (UBound(refs)+1)/2
        Set doc = sw.OpenDoc6(ap, 2, 3, "V8_FEA_Idealized", e, w)
'''+s[j:]
s=s.replace('doc.GetPathName, root & baseFile','doc.GetPathName, job & "FG_Review.SLDASM"').replace('doc.GetPathName, root & "Dual_Column_BackToBack_V8.SLDASM"','doc.GetPathName, job & "FG_Review.SLDASM"').replace('c.GetPathName, root & "Parts','c.GetPathName, job & "Parts').replace('    IsSidePart =','    leaf=Replace(leaf,"_fg.sldprt",".sldprt")\n    IsSidePart =')
s=s.replace('    CheckFour\n','    AssertIsolatedAssembly CreateObject("Scripting.FileSystemObject"), doc\n    CheckFour\n')
s=s.replace('    Check sw.GetDocumentCount = 0, "Other documents still loaded"','    Dim tmp As String\n    tmp=STAGING & "FG_Source_Copy.SLDASM"').replace('        Set doc = sw.OpenDoc6(src,2,3,','        If Not Exists(tmp) Then fs.CopyFile src,tmp,False\n        CheckDeps tmp,STAGING\n        Set doc = sw.OpenDoc6(tmp,2,3,')
s=s.replace('Check CBool(doc.GetReadOnlyState()), "Expected read-only FE"','Check Exists(job & "FG_LC2\solved.txt"), "Not completed"')
a.write_text(s,'ascii')
