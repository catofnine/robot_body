$ErrorActionPreference='Stop'
$d=$PSScriptRoot
$src=Join-Path (Split-Path $d -Parent) 'solidworks_fixed_column_V8'
$hashes=@{}
$lines=Get-Content "$src/SHA256_V8.txt"
foreach($line in $lines){
 if($line -notmatch '^([A-F0-9]{64})  (.+)$'){throw "Bad source manifest row $line"}
 $expected=$Matches[1];$rel=$Matches[2]
 $f=[IO.File]::Open((Join-Path $src $rel),'Open','Read',([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
 try{$actual=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($f))}finally{$f.Dispose()}
 if($actual -ne $expected){throw "V8 source mismatch $rel"}
 $hashes[$rel]=$expected
}
$asm='Dual_Column_BackToBack_V8.SLDASM'
$cad=@($asm)+@(Get-ChildItem "$src/Parts" -Filter '*.SLDPRT' | Where-Object Name -NotLike '~$*' | ForEach-Object {"Parts\$($_.Name)"})
if($cad.Count -ne 63){throw 'Unexpected formal CAD count'}
foreach($rel in $cad){
 if(!$hashes.ContainsKey($rel)){throw "Not in the source manifest $rel"}
 if(!(Test-Path "$d/$rel")){Copy-Item -LiteralPath "$src/$rel" -Destination "$d/$rel"}
 (Get-Item -LiteralPath "$d/$rel").IsReadOnly=$false
 if((Get-FileHash -LiteralPath "$d/$rel").Hash -ne $hashes[$rel]){throw "Copy mismatch $rel"}
}
$cad | Select-Object -Skip 1 | Set-Content "$d/Audit/PartsToRelink.txt" -Encoding ascii
"V8 source SHA-256 baseline verified: $($lines.Count); clone count: $($cad.Count);" | Set-Content "$d/Audit/Source_Verification.txt"
