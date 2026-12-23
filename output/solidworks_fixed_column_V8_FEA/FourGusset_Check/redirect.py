from pathlib import Path as P
s=P("FourReview.bas").read_text("ascii").replace("FourReview","FourRunner")
s=s.replace('        CheckDeps ap, root','        AssertWorkFile fs,ap,root')
i=s.index('            If InStr(1,src,root')
j=s.index('        Log "CLONE',i)
s=s[:i]+r'''            Dim fromFE As String, replaced As Boolean
            If InStr(1,src,job & "Parts\",vbTextCompare)<>1 Then
                Check InStr(1,src,root & "Parts\",vbTextCompare)=1 Or InStr(1,src,STAGING & "Parts\",vbTextCompare)=1,"Unrecognized original " & src
                fromFE=root & "Parts\" & fs.GetFileName(src)
                AssertWorkFile fs,fromFE,root
                target=job & "Parts\" & fs.GetBaseName(src) & "_FG.SLDPRT"
                AssertWorkFile fs,target,root
                replaced=sw.ReplaceReferencedDocument(ap,fromFE,target)
                If Not replaced And StrComp(fromFE,src,vbTextCompare)<>0 Then replaced=sw.ReplaceReferencedDocument(ap,src,target)
                Log "REPLACE " & i & " " & src & " =" & replaced
            End If
        Next
        refs=sw.GetDocumentDependencies2(ap,False,False,False)
        For i=LBound(refs)+1 To UBound(refs) Step 2
            Check InStr(1,CStr(refs(i)),job & "Parts\",vbTextCompare)=1,"Wrong clone ref " & refs(i)
        Next
'''+s[j:]
s=s.replace('    Check study Is Nothing, "Study already exists"','''    If Not study Is Nothing Then
        label=label & "_" & Format$(Now,"hhmmss")
        Set study=Nothing
    End If''')
s=s.replace('        Set doc = sw.OpenDoc6(ap, 2, 3,','        Set doc = sw.OpenDoc6(ap, 2, 3,')
s=s.replace('    Check doc.ShowConfiguration2("V8_FEA_Idealized"), "FEA config"','''    If doc.ConfigurationManager.ActiveConfiguration.Name <> "V8_FEA_Idealized" Then Check doc.ShowConfiguration2("V8_FEA_Idealized"), "FEA config"''')
s=s.replace('    Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "Wrong FEA doc"','''    Check StrComp(doc.GetPathName, job & "FG_Review.SLDASM", vbTextCompare) = 0, "Wrong FEA doc"
    If StrComp(sw.ActiveDoc.GetPathName,doc.GetPathName,vbTextCompare)<>0 Then Set doc=sw.ActivateDoc3(doc.GetTitle,False,2,e)''')
P('FourRunner.bas').write_text(s,'ascii')
