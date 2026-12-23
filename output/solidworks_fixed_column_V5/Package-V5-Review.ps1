param([switch]$Finalize)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$directory=Split-Path $root -Parent
$handoff=Join-Path $directory 'Gemini_Handoff/2026-12-07_V5_Review'
$parts=@(Get-ChildItem -LiteralPath (Join-Path $root 'Parts') -Filter '*.SLDPRT' | Where-Object Name -NotLike '~$*')
$assemblies=@(Get-ChildItem -LiteralPath $root -Filter '*.SLDASM' | Where-Object Name -NotLike '~$*')
$log=Get-Content -LiteralPath (Join-Path $root 'Audit/SolidWorks_V5_native.txt')
$native=@($log | Where-Object {$_ -match '^(V5 ERROR|REBUILD|CARRIER|CONFIG|CLASH|SCREEN|ASSEMBLY SAVED|Native build complete|ARM SAVE-AS-PART|NATIVE |V5 PROPERTY|V5 MATERIAL|V5 PART AUDIT|RIGID |POSE ERROR|TRAVEL PROBE|PART REBUILD)'})
$record=@(
    'V5 验证记录 · 2026-12-07'
    "SolidWorks 原生零件文件 $($parts.Count) 个"
    "SolidWorks 原生装配文件 $($assemblies.Count) 个"
    ($assemblies.Name -join ' / ')
    'SolidWorks 原始日志见 Audit/SolidWorks_V5_native.txt，以下摘录保留了调试失败和最终成功记录。'
    $native
    ''
    'OCCT WASM 的实体验证'
    '机械包络在行程 0 / 300 / 600 mm 的实体干涉分别为 0 / 0 / 0。'
    'XI1305 原厂固定姿态在单臂直连及单柱双臂模式下，各按 0 / 300 / 600 mm 计算，已建实体与机械臂相交计数均为 0。'
    '连续运动、真实气管出线及标准件未提供 STEP 的区域不计入这组结果。'
    '详见 Audit/BRep_Envelope_Clashes_V5.json、Audit/XI1305_Integrated_BRep_Check.json。'
    ''
    (Get-Content -LiteralPath (Join-Path $root 'Audit/Historical_Source_Verification.txt'))
)
$record | Set-Content -LiteralPath (Join-Path $root 'verification_V5.txt') -Encoding utf8
if (-not $Finalize) {return}
$sha=[Security.Cryptography.SHA256]::Create()
try {
    $files=Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {$_.Name -notlike '~$*' -and $_.Name -ne 'SHA256_V5.txt'} | Sort-Object FullName
    $lines=foreach ($f in $files) {
        $stream=[IO.File]::Open($f.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        try {$hex=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')} finally {$stream.Dispose()}
        "$hex  $($f.FullName.Substring($root.Length+1))"
    }
    $lines | Set-Content -LiteralPath (Join-Path $root 'SHA256_V5.txt') -Encoding utf8
} finally {$sha.Dispose()}
foreach ($name in @('V5工程结构评审.md','V5_BOM采购选型清单.md','V5_BOM采购选型清单.csv','verification_V5.txt','SHA256_V5.txt','Audit/BRep_Envelope_Clashes_V5.json','Audit/XI1305_Integrated_BRep_Check.json','Audit/Historical_Source_Verification.txt','Audit/xarm6_base_specs.md')) {
    Copy-Item -LiteralPath (Join-Path $root $name) -Destination $handoff -Force
}
Get-ChildItem -LiteralPath (Join-Path $root 'Screenshots') -Filter '*.png' -File | Copy-Item -Destination $handoff -Force
$zip="$handoff.zip"
$staging="$handoff.build.zip"
if (Test-Path -LiteralPath $staging) {throw "Existing temporary archive $staging"}
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($handoff,$staging,[IO.Compression.CompressionLevel]::Optimal,$false)
$opened=[IO.Compression.ZipFile]::OpenRead($staging)
try {
    if ($opened.Entries.Count -ne @(Get-ChildItem -LiteralPath $handoff -Recurse -File).Count) {throw 'ZIP entry count mismatch'}
    $opened.Entries | Select-Object FullName,Length
} finally {$opened.Dispose()}
Move-Item -LiteralPath $staging -Destination $zip -Force



