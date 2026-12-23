$ErrorActionPreference='Stop'
$d=$PSScriptRoot
$source=Join-Path (Split-Path $d -Parent) 'solidworks_fixed_column_V7'
$manifest=Get-Content "$source/SHA256_V7.txt"
foreach($line in $manifest){
 if($line -notmatch '^([A-F0-9]{64})  (.+)$'){throw "Invalid source manifest"}
 $expect=$Matches[1]; $rel=$Matches[2]
 $f=[IO.File]::Open((Join-Path $source $rel),[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
 try{$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($f))}finally{$f.Dispose()}
 if($hash -ne $expect){throw "V7 source mismatch $rel"}
}
"V7 full manifest verified: $($manifest.Count) matches, 0 differences" | Set-Content "$d/Audit/Source_Verification.txt"
$skip='^V7_(01|02|06|12|13|25|26|27|28|29|32)_'
foreach($set in @(@('Reuse.tsv','Reuse.tsv'),@('New_Local.tsv','Extra_Local.tsv'),@('Shared.tsv','Shared.tsv'),@('New_Global.tsv','Extra_Global.tsv'))){
 $rows=foreach($s in Get-Content "$source/Audit/$($set[0])"){
  $row=$s -split "`t";if($row[0] -match $skip){continue}
  $old=$row[0];$row[0]=$old -replace '^V7_','V8_'
  Copy-Item -LiteralPath "$source/Parts/$old.SLDPRT" -Destination "$d/Parts/$($row[0]).SLDPRT"
  Copy-Item -LiteralPath "$source/STEP/$old.step" -Destination "$d/STEP/$($row[0]).step"
  $row -join "`t"
 }
 $rows|Set-Content "$d/Audit/$($set[1])" -Encoding ascii
}
Get-Content "$d/Audit/Source_Verification.txt"
