$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$report=Get-Content -LiteralPath (Join-Path $root 'Audit/SolidWorks_V6_native.txt')
$occt=Get-Content -Raw -LiteralPath (Join-Path $root 'Audit/OCCT_V6_Check.json') | ConvertFrom-Json
$head=@('V6 验证原始读回 · 2026-12-08','SolidWorks 2024 SP0.1 (32.0.1)','')
$head+=Get-Content -LiteralPath (Join-Path $root 'Audit/Source_Verification.txt')
$head+=@('','OCCT B-rep STEP 静态检查')
$head+=foreach($case in $occt.audit){"$($case.name) L=$($case.l) R=$($case.r) Panel=$($case.z) LockPin=$($case.pin) count=$($case.interference.Count)"}
$head+=@('','连续行程扫掠包围盒保守下界 (mm)')
$head+=foreach($item in $occt.continuousSweptBoundingBoxLowerBounds.PSObject.Properties){'{0}: {1:F3} ({2})' -f $item.Name,$item.Value.mm,($item.Value.pair -join ' / ')}
$head+=@('Slide block lower face Z196.25 - outer gusset top Z176 = 20.25 mm.','XI1305 compound is read and used as supplied. OCCT aggregate isValid does not pass; source arm recurses as native multibody.','', 'SolidWorks 执行记录（含早期调试过程，最终记录从 CHECKPOINT 开始）')
$head+=$report | Where-Object {$_ -match '^(REVISION|FINAL|POSITION|POSE |LIMIT|INTERFERENCE|CLASH|REPLACED|CHECKPOINT|CORRECTED|MATERIAL|PROBE|SCREEN|ERROR)'}
$head | Set-Content -LiteralPath (Join-Path $root 'verification_V6.txt') -Encoding utf8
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
 $files=Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {$_.Name -notlike '~$*' -and $_.Name -ne 'SHA256_V6.txt'} | Sort-Object FullName
 $rows=foreach($q in $files){'{0}  {1}' -f (Measure-SharedHash $q.FullName),$q.FullName.Substring($root.Length+1)}
 $rows | Set-Content -LiteralPath (Join-Path $root 'SHA256_V6.txt') -Encoding utf8
 foreach($line in $rows){
  if($line -notmatch '^([A-F0-9]{64})  (.+)$'){throw 'Invalid SHA row'}
  $expected=$Matches[1];$name=$Matches[2]
  if((Measure-SharedHash (Join-Path $root $name)) -ne $expected){throw "SHA readback mismatch $name"}
 }
 "SHA verified: $($rows.Count) files"
}finally{$sha.Dispose()}
$handoff=Join-Path (Split-Path $root -Parent) 'Gemini_Handoff/2026-12-08_V6_Review'
New-Item -ItemType Directory -Path $handoff -Force | Out-Null
foreach($name in @('V6工程结构评审.md','V6_BOM采购选型清单.csv','V6_BOM采购选型清单.md','verification_V6.txt','SHA256_V6.txt','Audit/OCCT_V6_Check.json','Audit/Source_Verification.txt')){
 Copy-Item -LiteralPath (Join-Path $root $name) -Destination $handoff -Force
}
Get-ChildItem -LiteralPath (Join-Path $root Screenshots) -Filter '*.png' -File | Copy-Item -Destination $handoff -Force
@(
 '# Gemini 交接说明 · V6 背靠背双立柱',
 '',
 '先阅读 V6 工程结构评审和验证记录。双柱侧向朝外，后置控制面板沿 +Y 侧手动滑槽布置。',
 '',
 '重点评审共享基础与桥板的受力、外侧筋焊趾净截面、控制面板锁销与走线、连续升降和端位验证，以及 DIC 隔振。',
 '',
 '原生总装和零件位于本地 V6 目录。ZIP 用于资料评阅，包含报告、BOM、核验日志和 PNG。'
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
