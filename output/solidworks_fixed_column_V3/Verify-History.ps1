param([switch]$AppendToVerification)
$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$sourcePackage = Join-Path $workspace 'output\Gemini_Handoff\2026-12-01_V3_Selection'
$baseline = @(Import-Csv -LiteralPath (Join-Path $PSScriptRoot 'history_baseline.csv'))
$expected = @{}
foreach ($row in $baseline) {
    $expected.Add($row.Relative, $row)
}
$paths = @($baseline.Root | Sort-Object -Unique)
$found = 0
foreach ($root in $paths) {
    $directory = Join-Path $workspace $root
    foreach ($file in Get-ChildItem -LiteralPath $directory -File -Recurse -Force | Where-Object Name -NotLike '~$*') {
        $rel = $file.FullName.Substring($workspace.Length + 1)
        $row = $expected[$rel]
        if (!$row) { throw "Unexpected historical file: $rel" }
        if (!$file.IsReadOnly) { throw "Historical file is not read-only: $rel" }
        if ((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -ne $row.SHA256) { throw "Historical file content changed: $rel" }
        if ($file.LastWriteTimeUtc.ToString('o') -ne $row.LastWriteUtc) { throw "Historical file timestamp changed: $rel" }
        $found++
    }
}
if ($found -ne $baseline.Count) { throw 'Historical file count changed.' }
$matchesFound = 0
foreach ($line in Get-Content -LiteralPath (Join-Path $sourcePackage 'SHA256.txt')) {
    if ($line -match '^([A-Fa-f0-9]{64})  (CAD_V2_1/.+)$') {
        $file = Join-Path $sourcePackage $Matches[2]
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $Matches[1]) { throw "CAD_V2_1 manifest mismatch: $file" }
        $matchesFound++
    }
}
if ($matchesFound -ne 17) { throw 'Expected 17 CAD_V2_1 manifest items.' }
$result = "Historical audit PASS. $found file hashes, last-write timestamps and read-only flags match. CAD_V2_1 manifest 17/17."
if ($AppendToVerification) { Add-Content -LiteralPath (Join-Path $PSScriptRoot 'verification_V3.txt') -Value $result -Encoding UTF8 }
Write-Output $result
