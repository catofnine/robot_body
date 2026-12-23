from pathlib import Path as P
B=P('../../../mcp_server')
d=(B/'McpBridgeDispatcher.bas').read_text()
l=(B/'McpInbox.bas').read_text()
s=P('../OpenFEA/Rayleigh.bas').read_text()
v=P('../V8FEAFinal.bas').read_text()
def sub(t,a,b):return t[t.index(a):t.index(b,t.index(a))]
t='Attribute VB_Name = "FourReview"\n'+sub(s,'Option Explicit','Public Sub RunHorizontal')
t+=sub(d,'Private Const BRIDGE','Private Const root')+sub(d,'Private Const STEP_AP','Public Sub Main')
t+=r'''Private Const baseFile As String = "Dual_Column_BackToBack_V8.SLDASM"
Private Const job As String = "E:\research\robot_body\output\solidworks_fixed_column_V8_FEA\FourGusset_Check\"
'''
t+=l[l.index('Private Declare'):].replace('StartListening','ListenFour').replace('McpBridgeDispatcher.Main','DispatchFour').replace('    Do While running','    Do While running And Not fs.FileExists(job & "return_listener.txt")').replace('End Sub','    If fs.FileExists(job & "return_listener.txt") Then McpInbox.StartListening\nEnd Sub')
t+=sub(d,'Public Sub Main()', '    Set sw = Application.SldWorks').replace('Public Sub Main','Private Sub DispatchFour').replace('Dim sw As Object, doc As Object, fso','Dim fso')
t+='''    Set sw=Application.SldWorks
    If operation = "assembly_status" Then
        Set doc=sw.ActiveDoc
    Else
        Check operation="run_macro" And matches(0).SubMatches(5)="McpBridgeDispatcher.swp" And matches(0).SubMatches(6)="FourReview","Only four-gusset jobs allowed"
        Select Case CStr(matches(0).SubMatches(7))
        Case "StartCases"
            StartCases
        Case "FreezeFour"
            FreezeFour
        Case Else
            Err.Raise 4201, , "Unknown procedure"
        End Select
    End If
    Check Not doc Is Nothing, "No active document"
    Set assy=doc
'''
t+=sub(d,'    payload = Header(taskId, operation, "ok")','Private Function AuditStagingV8').replace('doc.GetComponentCount(False)','assy.GetComponentCount(False)')
t+=sub(d,'Private Function IsSidePart','Private Sub RunV8Modal')
t+=P('controller.vba').read_text(encoding='utf-8-sig')
t+=s[s.index('Private Sub ExecuteCase'):]
t=t.replace('label = Choose(id, "Rayleigh_X", "Rayleigh_Y")','label = Choose(id, "FG_LC1", "FG_LC2", "FG_X", "FG_Y")').replace('cfg = IIf(id = 4, "V8_FEA_BrakeOnly", "V8_FEA_Idealized")','cfg = "V8_FEA_Idealized"\n    If Exists(job & label & "\\solved.txt") Then Exit Sub')
t=t.replace('root & "OpenFEA\\" & label','job & label').replace('root & "OpenFEA\\horizontal.log"','job & "execution.log"')
t=t.replace('    If id < 5 Then ApplyGravity zRef','''    CheckFour
    If id < 3 Then
        StaticGravity zRef
    Else
        ApplyGravity zRef
    End If''')
t=t.replace('        Mass face, 18.7, s * 0.48, -0.18, 1.02',sub(v,'            Select Case id','            Case 3')+'''            Case Else
                Mass face, 18.7, s * 0.48, -0.18, 1.02
            End Select''')
t=t.replace('activeCase = 1, 9.81','activeCase = 3, 9.81').replace('activeCase = 2, -9.81','activeCase = 4, -9.81')
t=t.replace('    Log "ERROR case=" & id & " stage=" & phase & " " & Err.Description','    Dim failure As String\n    failure = "ERROR case=" & id & " stage=" & phase & " " & Err.Description\n    Log failure\n    Err.Raise 4201, , failure')
t=t[:t.index('    Set result = study.Results')]+'    WriteLine job & label & "\\solved.txt", "RunAnalysis=0"\nEnd Sub\n\n'+t[t.index('Private Function Exists'):]
t+=sub(v,'Private Sub ApplyGravity','Private Sub Mass').replace('Sub ApplyGravity','Sub StaticGravity')
t=t.replace('doc.GetComponentCount(False)','assy.GetComponentCount(False)')
t=t.replace('    If study Is','    If study Is')
P('FourReview.bas').write_text(t,encoding='ascii')
print(len(t))

