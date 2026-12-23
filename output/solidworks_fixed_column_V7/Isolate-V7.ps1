$ErrorActionPreference='Stop'
$d=$PSScriptRoot
$source=Join-Path (Split-Path $d -Parent) 'solidworks_fixed_column_V6'
$m=@{}
Get-Content "$source/SHA256_V6.txt" | ForEach-Object {if($_ -match '^([A-F0-9]{64})  (.+)$'){$m[$Matches[2]]=$Matches[1]}}
$native=@(Get-ChildItem "$source/Parts" -Filter '*.SLDPRT' -File | Where-Object Name -NotLike '~$*')
$native+=Get-Item "$source/Dual_Column_BackToBack_V6.SLDASM"
foreach($f in $native){
 $rel=$f.FullName.Substring($source.Length+1)
 $stream=[IO.File]::Open($f.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
 try{$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream))}finally{$stream.Dispose()}
 if($hash -ne $m[$rel]){throw "V6 native mismatch $rel actual=$hash expected=$($m[$rel])"}
}
"V6 formal CAD manifest: $($native.Count) matches" | Set-Content "$d/Audit/Source_Verification.txt"
$skip='^V6_(02|05|11|13|14|17|18|19|21|24|27)_|^V6_15_Outer_Gusset_Side'
foreach($table in @(@('Reuse.tsv','Reuse.tsv'),@('New_Corrected.tsv','Shared.tsv'))){
 $rows=foreach($line in Get-Content "$source/Audit/$($table[0])"){
  $row=$line -split "`t"
  if($row[0] -match $skip){continue}
  $old=$row[0];$row[0]=$old -replace '^V6_','V7_'
  if(!(Test-Path "$d/Parts/$($row[0]).SLDPRT")){Copy-Item -LiteralPath "$source/Parts/$old.SLDPRT" -Destination "$d/Parts/$($row[0]).SLDPRT"}
  if(!(Test-Path "$d/STEP/$($row[0]).step")){Copy-Item -LiteralPath "$source/STEP/$old.step" -Destination "$d/STEP/$($row[0]).step"}
  $row -join "`t"
 }
 $rows | Set-Content "$d/Audit/$($table[1])" -Encoding ascii
}
$s=Get-Content "$source/Audit/Compare-History.ps1" -Raw
$s=$s.Replace("'solidworks_fixed_column_V5')","'solidworks_fixed_column_V5','solidworks_fixed_column_V6')")
Set-Content "$d/Audit/Compare-History.ps1" -Value $s -Encoding utf8
& "$d/Audit/Compare-History.ps1"
Get-Content "$d/Audit/Source_Verification.txt"

