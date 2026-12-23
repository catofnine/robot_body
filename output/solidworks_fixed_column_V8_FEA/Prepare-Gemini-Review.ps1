$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$plots = @(
    'FEA_LC1_Stress', 'FEA_LC2_Stress', 'FEA_LC2_Displacement',
    'FEA_LC3_Twist_Displacement', 'FEA_Modal_Mode1', 'FEA_Modal_Mode2'
)
$converted = @()
foreach ($name in $plots) {
    $bitmap = Join-Path $root "Results/$name.bmp"
    if (!(Test-Path -LiteralPath $bitmap -PathType Leaf)) { continue }
    Add-Type -AssemblyName System.Drawing
    $image = [System.Drawing.Image]::FromFile($bitmap)
    try {
        $png = Join-Path $root "$name.png"
        $image.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
        $converted += $png
    } finally {
        $image.Dispose()
    }
}

python (Join-Path $root 'Extract-Optical.py')
if ($LASTEXITCODE -ne 0) { throw 'FEA optical probe extraction failed.' }
python (Join-Path $root 'Write-FEA-Report.py')
if ($LASTEXITCODE -ne 0) { throw 'FEA report generation failed.' }

$reviewFiles = @(
    'V8_FEA_Simulation_Report.md', 'V8_FEA_Results.json', 'Gemini交接说明.md',
    'Audit/Source_Verification.txt', 'Audit/CosmosWorks_Preflight.txt',
    'Audit/CosmosWorks_Studies.txt'
) | ForEach-Object { Join-Path $root $_ }
$destination = Join-Path $root 'V8_FEA_Gemini_Review.zip'
$images = $plots | ForEach-Object { Join-Path $root "$_.png" } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }
$listings = Get-ChildItem -LiteralPath (Join-Path $root 'Results') -Recurse -File -Filter '*.OUT' | Select-Object -ExpandProperty FullName
Compress-Archive -LiteralPath ($reviewFiles + $images + $listings) -DestinationPath $destination -Force
Get-Item -LiteralPath $destination
