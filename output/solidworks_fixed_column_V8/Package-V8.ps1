$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$report=Get-Content -LiteralPath (Join-Path $root 'Audit/SolidWorks_V8_native.txt')
$occt=Get-Content -Raw -LiteralPath (Join-Path $root 'Audit/OCCT_V8_Check.json') | ConvertFrom-Json
$head=@('V8 验证原始读回 · 2026-12-08','SolidWorks 2024 SP0.1 (32.0.1)','')
$head+=Get-Content -LiteralPath (Join-Path $root 'Audit/Source_Verification.txt')
$head+=@('','OCCT B-rep STEP 静态检查')
$head+=foreach($case in $occt.audit){"$($case.name) L=$($case.l) R=$($case.r) Panel=$($case.z) LockPin=$($case.pin) count=$($case.interference.Count)"}
$witness=Get-Content -Raw -LiteralPath (Join-Path $root 'Audit/Hole_Witnesses_V8.json') | ConvertFrom-Json
$head+=@('','DFM 布置验证')
$head+=foreach($step in $occt.adjustment){"Root seat shift=$($step.shiftMm) mm interference=$($step.hits.Count) scope=$($step.scope)"}
$head+="B-rep hole and slot witnesses: $($witness.Count); failed $(@($witness | Where-Object {-not $_.pass}).Count)"
$access=Get-Content -Raw -LiteralPath (Join-Path $root 'Audit/XI1305_Axial_Access_V8.json') | ConvertFrom-Json
$head+="XI1305 axial tool-access probes: $($access.results.Count); failed $(@($access.results | Where-Object {-not $_.pass}).Count)"
$head+=$access.scope
$head+=@('','2026-12-09 恢复审核')
$head+=Get-Content -LiteralPath (Join-Path $root 'Audit/Resume_Verification_2026-12-09.txt')
$head+=@('','连续行程扫掠包围盒保守下界 (mm)')
$head+=foreach($item in $occt.continuousSweptBoundingBoxLowerBounds.PSObject.Properties){'{0}: {1:F3} ({2})' -f $item.Name,$item.Value.mm,($item.Value.pair -join ' / ')}
$head+=@('C-slot wear strips: 3 mm; shoe to liner nominal gap: 0.15 mm.','XI1305 compound is read and used as supplied. OCCT aggregate isValid does not pass; source arm recurses as native multibody.','', 'SolidWorks 执行记录（含原始配置与最终法兰复验）')
$head+=$report | Where-Object {$_ -match '^(REVISION|FINAL|POSITION|POSE |LIMIT|INTERFERENCE|CLASH|REPLACED|CHECKPOINT|CORRECTED|MATERIAL|PROBE|SCREEN|ERROR|PART CHECK|PART REBUILD|REVISED |FINALIZE ERROR)'}
$head | Set-Content -LiteralPath (Join-Path $root 'verification_V8.txt') -Encoding utf8
Add-Type -AssemblyName System.Drawing
Get-ChildItem -LiteralPath (Join-Path $root 'Screenshots') -File -Filter '*.bmp' | ForEach-Object {
 $img=[Drawing.Image]::FromFile($_.FullName)
 try{$img.Save([IO.Path]::ChangeExtension($_.FullName,'.png'),[Drawing.Imaging.ImageFormat]::Png)}finally{$img.Dispose()}
}
$sha=[Security.Cryptography.SHA256]::Create()
function Measure-SharedHash($path){
 $file=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
 try{return [BitConverter]::ToString($sha.ComputeHash($file)).Replace('-','')}finally{$file.Dispose()}
}
try{
 $files=Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {$_.Name -notlike '~$*' -and $_.Name -ne 'SHA256_V8.txt'} | Sort-Object FullName
 $rows=foreach($q in $files){'{0}  {1}' -f (Measure-SharedHash $q.FullName),$q.FullName.Substring($root.Length+1)}
 $rows | Set-Content -LiteralPath (Join-Path $root 'SHA256_V8.txt') -Encoding utf8
 foreach($line in $rows){
  if($line -notmatch '^([A-F0-9]{64})  (.+)$'){throw 'Invalid SHA row'}
  $expected=$Matches[1];$name=$Matches[2]
  if((Measure-SharedHash (Join-Path $root $name)) -ne $expected){throw "SHA readback mismatch $name"}
 }
 "SHA verified: $($rows.Count) files"
}finally{$sha.Dispose()}
$handoff=Join-Path (Split-Path $root -Parent) 'Gemini_Handoff/2026-12-08_V8_Review'
New-Item -ItemType Directory -Path $handoff -Force | Out-Null
foreach($name in @('V8工程结构评审.md','V8_BOM采购选型清单.csv','V8_BOM采购选型清单.md','verification_V8.txt','SHA256_V8.txt','Audit/OCCT_V8_Check.json','Audit/Hole_Witnesses_V8.json','Audit/XI1305_Axial_Access_V8.json','Audit/Resume_Verification_2026-12-09.txt','Audit/Source_Verification.txt')){
 Copy-Item -LiteralPath (Join-Path $root $name) -Destination $handoff -Force
}
Get-ChildItem -LiteralPath (Join-Path $root Screenshots) -Filter '*.png' -File | Copy-Item -Destination $handoff -Force
@(
 '# Gemini 交接说明 · V8 制造与装配',
 '',
 '先阅读 V8 工程结构评审和验证记录。重点复核可拆底座和定位销、底脚腰孔与顶丝、POM 滑靴以及 XI1305 五孔接口。',
 '',
 '重点评审底法兰窗强度、配铰公差、工具接近性、衬条耐磨及带张力。',
 '',
 '原生总装和零件位于本地 V8 目录。ZIP 用于资料评阅，包含报告、BOM、核验日志和 PNG。'
) | Set-Content -LiteralPath (Join-Path $handoff 'Gemini交接说明.md') -Encoding utf8
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temporary="$handoff.build.zip"
if(Test-Path -LiteralPath $temporary){throw "Existing $temporary"}
[IO.Compression.ZipFile]::CreateFromDirectory($handoff,$temporary,[IO.Compression.CompressionLevel]::Optimal,$false)
$zip=[IO.Compression.ZipFile]::OpenRead($temporary)
try{
 if($zip.Entries.Count -ne @(Get-ChildItem -LiteralPath $handoff -File).Count){throw 'ZIP verification failed'}
 $zip.Entries | Select-Object Name,Length
}finally{$zip.Dispose()}
Move-Item -LiteralPath $temporary -Destination "$handoff.zip" -Force



