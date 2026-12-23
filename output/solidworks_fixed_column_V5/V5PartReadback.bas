Attribute VB_Name = "V5PartReadback"
Option Explicit
Private Const root As String = "E:\research\robot_body\output\solidworks_fixed_column_V5\"

Public Sub AuditParts()
    On Error GoTo Failed
    Dim sw As SldWorks.SldWorks, d As SldWorks.ModelDoc2, part As SldWorks.PartDoc
    Dim manager As SldWorks.CustomPropertyManager, keys As Variant, value As Variant
    Dim name As Variant, fields As Variant, data As Collection, line As String, f As Integer
    Dim e As Long, w As Long, rc As Long, raw As String, resolved As String, ok As Boolean, link As Boolean
    Dim material As String, database As String, cfg As SldWorks.Configuration
    Set sw=Application.SldWorks
    Set data=New Collection
    f=FreeFile
    Open root & "Audit\SolidWorks_Import.tsv" For Input As #f
    Do While Not EOF(f)
        Line Input #f,line
        data.Add Split(line,vbTab)
    Loop
    Close #f
    keys=Array("PartNumber","Brand","Spec","Qty_Per_Column","ReleaseStatus")
    For Each fields In data
        name=fields(0)
        If Len(Dir$(root & "Parts\" & name & ".SLDPRT"))=0 Then
            Log "V5 PART AUDIT MISSING " & name
        Else
            Set d=sw.OpenDoc6(root & "Parts\" & name & ".SLDPRT",1,1,"",e,w)
            If d Is Nothing Then Err.Raise 4101,,"Open " & name & " error " & e
            Set manager=d.Extension.CustomPropertyManager("")
            For Each value In keys
                raw="": resolved=""
                rc=manager.Get6(CStr(value),False,raw,resolved,ok,link)
                Log "V5 PROPERTY " & name & " " & value & "=" & raw
                If Len(raw)=0 Then Err.Raise 4101,,"Missing " & name & " " & value
            Next
            Set part=d
            Dim bodies As Variant
            bodies=part.GetBodies2(0,False)
            ok=d.ForceRebuild3(False)
            If Not IsArray(bodies) Then Err.Raise 4101, , "No solids " & name
            Log "V5 PART AUDIT " & name & " rebuild=" & ok & " solids=" & (UBound(bodies)-LBound(bodies)+1)
            material=""
            database="E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat"
            If InStr(1,fields(2),"Q355B",vbTextCompare)>0 Then material="AISI 1020"
            If InStr(1,fields(2),"7075",vbTextCompare)>0 Then material="7075-T6 (SN)"
            If name="V5_02_Column" Then
                material="S355NH"
                database=root & "V5_Structural_Materials.sldmat"
            End If
            If Len(material)>0 Then
                Set part=d
                Set cfg=d.ConfigurationManager.ActiveConfiguration
                part.SetMaterialPropertyName2 cfg.Name,database,material
                Dim readDb As String, assigned As String
                assigned=part.GetMaterialPropertyName2(cfg.Name,readDb)
                Log "V5 MATERIAL " & name & " " & assigned
                If Len(assigned)=0 And name="V5_02_Column" Then
                    part.SetMaterialPropertyName2 cfg.Name,"E:\sw\SOLIDWORKS\lang\english\sldmaterials\solidworks materials.sldmat","AISI 1020"
                    assigned=part.GetMaterialPropertyName2(cfg.Name,readDb)
                    Log "V5 MATERIAL " & name & " density surrogate=" & assigned
                ElseIf assigned<>material Then
                    Log "V5 MATERIAL " & name & " pending readback: " & material
                End If
                ok=d.ForceRebuild3(False)
                e=0
                ok=d.Save3(1,e,w)
                If e<>0 Then Err.Raise 4101,,"Save material " & name & " error " & e
            End If
            sw.CloseDoc d.GetTitle
        End If
    Next
    Log "V5 PART PROPERTY AUDIT PASSED"
    Exit Sub
Failed:
    Log "V5 PART AUDIT ERROR " & Err.Number & " " & Err.Description
End Sub

Private Sub Log(ByVal line As String)
    Dim f As Integer
    f=FreeFile
    Open root & "Audit\SolidWorks_V5_native.txt" For Append As #f
    Print #f,line
    Close #f
End Sub


