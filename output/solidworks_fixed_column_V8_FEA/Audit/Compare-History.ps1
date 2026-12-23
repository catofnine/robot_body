param([switch]$After)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$versions=@('solidworks_fixed_column_v1','solidworks_fixed_column_V2','solidworks_fixed_column_V2_1','solidworks_fixed_column_V3','solidworks_fixed_column_V4','solidworks_fixed_column_V5','solidworks_fixed_column_V6','solidworks_fixed_column_V7','solidworks_fixed_column_V8')
$src=Split-Path $root -Parent
$sha=[Security.Cryptography.SHA256]::Create()
try {
 $rows=foreach($name in $versions){
  $directory=Join-Path $src $name
  foreach($f in Get-ChildItem -LiteralPath $directory -File -Recurse -Force | Where-Object Name -NotLike '~$*'){
   $stream=[IO.File]::Open($f.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
   try{$hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose()}
   [pscustomobject]@{Version=$name;Path=$f.FullName.Substring($directory.Length+1);Hash=$hash;ReadOnly=$f.IsReadOnly;Modified=$f.LastWriteTimeUtc.ToString('o')}
  }
 }
} finally{$sha.Dispose()}
$file=Join-Path $PSScriptRoot 'Historical_State_Before.csv'
if($After){
 $prior=Import-Csv -LiteralPath $file
 $now=$rows | ConvertTo-Csv | ConvertFrom-Csv
 $changes=@(Compare-Object $prior $now -Property Version,Path,Hash,ReadOnly,Modified)
 "Historical files compared: $($rows.Count); differences: $($changes.Count)" | Add-Content -LiteralPath (Join-Path $PSScriptRoot 'Source_Verification.txt')
 if($changes.Count){$changes|Format-Table;exit 1}
} else{
 $rows | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding utf8
 "Historical comparison baseline: $($rows.Count) files; writable in preflight: $(@($rows | Where-Object {-not $_.ReadOnly}).Count)" | Add-Content -LiteralPath (Join-Path $PSScriptRoot 'Source_Verification.txt')
}



