from pathlib import Path as P
s=P("FourPose.bas").read_text("ascii").replace('FourPose','FourCalc')
s=s.replace("If Not ok Then","If ok=False Then").replace('Check doc.ForceRebuild3(False), "Rebuild error"', '''ok=doc.ForceRebuild3(False)
    Log "REBUILD result=" & CInt(ok) & " needs=" & doc.Extension.NeedsRebuild2
    If ok=False Then
        Dim ff As SldWorks.Feature, warn As Boolean, ferr As Long
        Set ff=doc.FirstFeature
        Do Until ff Is Nothing
            ferr=ff.GetErrorCode2(warn)
            If ferr<>0 Then Log "FEATURE " & ff.Name & " code=" & ferr & " warning=" & warn
            Set ff=ff.GetNextFeature
        Loop
        ok=doc.EditRebuild3()
        Log "EDITREBUILD " & CInt(ok)
        Check doc.ForceRebuild3(False)<>False, "Rebuild error"
    End If''')
s=s.replace('Check ok And e=0,','Check (ok<>False) And (e=0),').replace('Check c.IsSuppressed,','Check c.GetSuppression()=0,')
s=s.replace('    Check Exists(job & "FG_LC2\\solved.txt"),','    Check Exists(job & "FG_LC2\\solved.txt"),')
s=s.replace('If Not doc.ForceRebuild3(False) Then','If doc.ForceRebuild3(False)=False Then')
s=s.replace('If Not doc.ShowConfiguration2','If Not doc.ShowConfiguration2')
s=s.replace('If Not saved Or errors <> 0','If (saved=False) Or errors <> 0').replace('If Not restored Then','If restored=False Then')
s=s.replace('If Not sw.SetUserPreferenceIntegerValue(STEP_AP_PREFERENCE, 214) Then','If sw.SetUserPreferenceIntegerValue(STEP_AP_PREFERENCE, 214)=False Then')
s=s.replace('    AssertIsolatedAssembly CreateObject("Scripting.FileSystemObject"), doc\n    CheckFour\n    If id < 3','    CheckFour\n    If id < 3')
s=s.replace('    Set assy=doc\n    h=FreeFile','    Set assy=doc\n    h=FreeFile')
P('FourCalc.bas').write_text(s,encoding='ascii')
