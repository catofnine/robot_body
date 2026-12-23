from pathlib import Path
s=Path('../V8FEAFinal.bas').read_text()
def part(start,end):
 return s[s.index(start):s.index(end,s.index(start))]
t=part('Option Explicit','Public Sub Main')+'''Public Sub RunHorizontal()
    ExecuteCase 1, False
    ExecuteCase 2, False
    Log "HORIZONTAL FINISHED"
End Sub

'''+part('Private Sub ExecuteCase','    label = Choose')+'''    label = Choose(id, "Rayleigh_X", "Rayleigh_Y")
'''+part('    cfg = IIf','    If solveOnly Then')+'''    Check study Is Nothing, "Study already exists"
'''+part('    Set study = manager.CreateNewStudy3','    If id = 5 Then')+'''    Set opts = study.StaticStudyOptions
    opts.UseSoftSpring2 = False
    opts.UseInertialRelief2 = False
'''+part('    opts.ResultFolder','    Dim saveOk As Boolean')+part('    phase = "permanent remote masses"','    phase = "case loads"')+'''    For s = -1 To 1 Step 2
        Set face = FaceAt(Instance("V8_12_", s), 1, -0.182)
        Mass face, 18.7, s * 0.48, -0.18, 1.02
    Next
    RunAndRead label
    Exit Sub
Failed:
    Log "ERROR case=" & id & " stage=" & phase & " " & Err.Description
End Sub

'''+part('Private Sub SetMaterials','    gy = 0#')+'''    gx = IIf(activeCase = 1, 9.81, 0)
    gy = IIf(activeCase = 2, -9.81, 0)
    b1 = gx * a(0) + gy * a(1)
    b2 = gx * a(3) + gy * a(4)
    g.GravityBeginEdit
    g.Unit = 0
    g.SetGravitationalAcclerationValues b1, b2, 0#
    g.ReverseDirectionAlongPlaneDir1_2 = (b1 < 0)
    g.ReverseDirectionAlongPlaneDir2_2 = (b2 < 0)
'''+part('    e = g.GravityEndEdit','Private Sub Wrench')+s[s.index('Private Sub RunAndRead'):]
t=t.replace('Audit\\CosmosWorks_Studies.txt','OpenFEA\\horizontal.log').replace('Results'+chr(92),'OpenFEA'+chr(92))
Path('Rayleigh.bas').write_text('Attribute VB_Name = "Rayleigh"\n'+t,encoding='ascii')
