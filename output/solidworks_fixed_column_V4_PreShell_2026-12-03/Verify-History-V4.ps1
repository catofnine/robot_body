$ErrorActionPreference='Stop'
$workspace=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$src=Join-Path $workspace 'output\solidworks_fixed_column_V3'
& "$src\Verify-History.ps1"
$expected=@(Import-Csv -LiteralPath "$PSScriptRoot\V3_Source_Baseline.csv")
if(@($expected | Where-Object Relative -Match '\.SLD(ASM|PRT)$').Count -ne 24){throw 'Invalid count in the approved V3 baseline'}
$files=@(Get-ChildItem -LiteralPath $src -File -Recurse -Force | Where-Object Name -NotLike '~$*')
if($files.Count -ne $expected.Count+1 -or @($files | Where-Object {!$_.IsReadOnly}).Count -ne 0) {throw 'V3 historical inventory or read-only status changed'}
foreach($row in $expected){
    $f=Get-Item -LiteralPath (Join-Path $src $row.Relative)
    if((Get-FileHash -LiteralPath $f.FullName).Hash -ne $row.SHA256 -or $f.LastWriteTimeUtc.ToString('o') -ne $row.LastWriteUtc) {throw "V3 source modified: $($row.Relative)"}
}
if((Get-FileHash -LiteralPath "$src\SHA256_V3.txt").Hash -ne (Get-FileHash -LiteralPath "$PSScriptRoot\Input\SHA256_V3_Source.txt").Hash){throw 'Original V3 manifest changed'}
$arm=Join-Path $workspace 'xArm 7 (XS1305).step'
if((Get-FileHash -LiteralPath $arm).Hash -ne (Get-FileHash -LiteralPath "$PSScriptRoot\Input\xArm7_XS1305.step").Hash){throw 'xArm7 STEP source changed'}
Write-Output 'V4 isolation audit PASS. V3 source baseline unchanged for all 41 files, including 24 native CAD files. The xArm source STEP is unchanged.'
