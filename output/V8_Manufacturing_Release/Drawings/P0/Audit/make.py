from pathlib import Path as P
import csv
src=P('../../_staging/FGRelease.bas').read_text('utf-8-sig')
def sub(a,b):return src[src.index(a):src.index(b,src.index(a))]
names=[r['part'] for r in csv.DictReader(open('../../Audit/STEP_2_OCCT_Recheck.csv',encoding='utf-8-sig')) if r['part'][3:5] in ('01','02','13','15','27')]
assert len(names)==9
P('Audit/list.txt').write_text('\n'.join(names))
s='''Attribute VB_Name = "P0Bridge"
Option Explicit
Private Const job As String = "'''+str(P.cwd())+r'''\" 
Private Const target As String = "Dual_Column_BackToBack_V8_4Gusset.SLDASM"
Private sw As SldWorks.SldWorks
Private phase As String
'''+sub("Private Const BRIDGE","Private Const FEA")+sub("Private Declare PtrSafe","Private manufacturing")+sub('Public Sub ListenRelease','    If operation = "assembly_status" Then').replace("ListenRelease","ListenP0").replace("FGRelease","P0Bridge").replace("    manufacturing=True","").replace('STAGING & "Audit','job & "Audit').replace('Log "','TraceP "')
s+=r'''    Dim fsDoc As Object, activePath As String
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
'''+sub('Failed:\n    Dim message','Private Sub AssertIsolatedAssembly').replace('message = Err.Description','message = phase & " " & Err.Number & " " & Err.Description')+sub('Private Sub AssertLocalTree','Private Function ConfigurationList')+sub('Private Function JsonString','Private Sub CheckDeps')
s+='\nPrivate Function PNames() As Variant\n PNames=Array('+','.join('"'+i+'"' for i in names)+')\nEnd Function\n'
s+=P('Audit/engine.txt').read_text()
P('Audit/P0Bridge.bas').write_text(s,encoding='ascii')

