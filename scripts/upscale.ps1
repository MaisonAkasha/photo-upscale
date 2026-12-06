# photo-upscale for Windows (PowerShell 5.1 or 7): same behaviour as upscale.sh on macOS and Linux.
# Enlarges and sharpens photos 100% locally with the open-source Upscayl engine (upscayl-bin, Real-ESRGAN),
# without installing the Upscayl app, without an account.
#
#   powershell -ExecutionPolicy Bypass -File upscale.ps1 [-WhichGpu] [-Fast] [-Model standard|high-fidelity|lite]
#       [-Tta|-NoTta] [-Gpu N] [-Scale 2|3|4] [-Format jpg|png|webp] <photo or folder> [output folder]
#
# First run downloads the engine and the AI model once into %LOCALAPPDATA%\photo-upscale
# (or $env:PHOTO_UPSCALE_HOME), checked against fixed SHA-256 hashes. When the computer has several
# graphics chips, the most powerful one is used explicitly; on a dedicated GPU a single photo also gets
# the extra-accurate TTA mode. Never overwrites a file, never deletes anything.

param(
    [Parameter(Position = 0)][string]$InputPath = '',
    [Parameter(Position = 1)][string]$OutputPath = '',
    [switch]$WhichGpu,
    [switch]$Fast,
    [ValidateSet('standard', 'high-fidelity', 'lite')][string]$Model = 'standard',
    [switch]$Tta,
    [switch]$NoTta,
    [ValidateRange(0, 99)][int]$Gpu = -1,
    [ValidateSet(2, 3, 4)][int]$Scale = 4,
    [ValidateSet('', 'jpg', 'png', 'webp')][string]$Format = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # much faster downloads in Windows PowerShell 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$EngineTag = '20251207-174704'
$EngineSha = '1F0F65C5D2ADE866555E2AC467D35952C35A47080A4060FE56A1AB028F67258A'
$ModelsCommit = 'e1aeaf1217b6061b4212b87c9fd421984f73e437'
$ModelSha = @{
    'upscayl-standard-4x.bin'   = '713ee713b0353afaa27976f0563a64a5043bd70b9bd8936c2e26e25ebcdbcddf'
    'upscayl-standard-4x.param' = '35330ececcea33b6c397a72548e788d5d53becee4734c50b7fada36e89f10a86'
    'upscayl-lite-4x.bin'       = '85ee266b632a765a725425ba6a5620c088c8aa2939a03063b2d83b3462724cc1'
    'upscayl-lite-4x.param'     = '22174924330297357434ad21ed0af7f4b820008d2a502b492754d130d4142714'
    'high-fidelity-4x.bin'      = '8a135402b4f39286121b76abb47601a6b7b7e8d4f3e999a5aaa45ed277824fb4'
    'high-fidelity-4x.param'    = '4576ed5c2fc5fa250d3c3d585ef02248f26abdfc1867088078f501fe71e5d61e'
}

$HomeDir = if ($env:PHOTO_UPSCALE_HOME) { $env:PHOTO_UPSCALE_HOME } else { Join-Path $env:LOCALAPPDATA 'photo-upscale' }
$EngineDir = Join-Path $HomeDir "engine-$EngineTag"
$ModelsDir = Join-Path $HomeDir 'models'

$ModelName = switch ($Model) { 'standard' { 'upscayl-standard-4x' } 'high-fidelity' { 'high-fidelity-4x' } 'lite' { 'upscayl-lite-4x' } }
if ($Fast) { $ModelName = 'upscayl-lite-4x' }
if (-not $WhichGpu) {
    if (-not $InputPath -or -not (Test-Path -LiteralPath $InputPath)) { [Console]::Error.WriteLine("Not found: $InputPath"); exit 2 }
    $InputItem = Get-Item -LiteralPath $InputPath
}

function Get-Checked([string]$Url, [string]$Dest, [string]$Expected) {
    # Download to .part, check the SHA-256, keep it only if it matches (a bad file is renamed .rejected).
    $part = "$Dest.part"
    Invoke-WebRequest -Uri $Url -OutFile $part -UseBasicParsing
    $got = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash
    if ($got -ne $Expected.ToUpper()) {
        Move-Item -LiteralPath $part -Destination "$Dest.rejected" -Force
        [Console]::Error.WriteLine("Checksum mismatch for $(Split-Path -Leaf $Dest): download refused.")
        exit 3
    }
    Move-Item -LiteralPath $part -Destination $Dest -Force
}

$Bin = Join-Path $EngineDir "upscayl-bin-$EngineTag-windows\upscayl-bin.exe"
if (-not (Test-Path -LiteralPath $Bin)) {
    Write-Host 'First run: downloading the upscaling engine (once)...'
    New-Item -ItemType Directory -Force -Path $EngineDir | Out-Null
    $zip = Join-Path $EngineDir 'engine.zip'
    Get-Checked "https://github.com/upscayl/upscayl-ncnn/releases/download/$EngineTag/upscayl-bin-$EngineTag-windows.zip" $zip $EngineSha
    Expand-Archive -LiteralPath $zip -DestinationPath $EngineDir -Force
}

New-Item -ItemType Directory -Force -Path $ModelsDir | Out-Null
foreach ($f in @("$ModelName.bin", "$ModelName.param")) {
    $dest = Join-Path $ModelsDir $f
    if (-not (Test-Path -LiteralPath $dest)) {
        Write-Host "Downloading the AI model $f (once)..."
        Get-Checked "https://raw.githubusercontent.com/upscayl/upscayl/$ModelsCommit/resources/models/$f" $dest $ModelSha[$f]
    }
}

# --- Graphics chips: listed once with a 16x16 test image, then the strongest one is picked. ---------
# Score: 0 software renderer, 1 integrated chip, 2 dedicated GPU.
function Get-GpuScore([string]$Name) {
    if ($Name -match 'llvmpipe|SwiftShader|lavapipe|Basic Render') { return 0 }
    if ($Name -match 'Paravirtual|VMware|VirtualBox|virtio|Hyper-V|Intel|UHD|Iris|Radeon\(TM\) Graphics|Radeon Graphics|Vega \d+ Graphics|Adreno') { return 1 }
    return 2
}
$GpuList = Join-Path $HomeDir "gpus-$EngineTag.txt"
if (-not (Test-Path -LiteralPath $GpuList) -or ((Get-Item -LiteralPath $GpuList).Length -eq 0)) {
    $probeDir = Join-Path $HomeDir 'probe'
    New-Item -ItemType Directory -Force -Path $probeDir | Out-Null
    $probe = Join-Path $probeDir 'probe.png'
    [IO.File]::WriteAllBytes($probe, [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAFklEQVR42mNoSAkgCTGMahjVMHw1AADuqTQQYa2YMwAAAABJRU5ErkJggg=='))
    $ErrorActionPreference = 'Continue'   # the engine writes its device list on stderr
    $lines = & $Bin -i $probe -o (Join-Path $probeDir 'probe-out.png') -m $ModelsDir -n $ModelName -s 2 2>&1 | ForEach-Object { "$_" }
    $probeCode = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($probeCode -eq -1073741515) {   # 0xC0000135: a DLL the engine needs is missing
        Write-Host 'The upscaling engine could not start: a Windows component is missing, either the Vulkan runtime'
        Write-Host '(vulkan-1.dll, installed with every graphics driver) or the Microsoft Visual C++ Redistributable.'
        Write-Host 'No usable graphics chip (Vulkan) was found. Update the graphics driver, then try again.'
        exit 5
    }
    $found = @{}
    foreach ($l in $lines) { if ($l -match '^\[(\d+) ([^\]]+)\]') { $found[$Matches[1]] = $Matches[2] } }
    $found.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)|$($_.Value)" } | Set-Content -LiteralPath $GpuList -Encoding UTF8
}
$bestId = $null; $bestName = ''; $bestScore = -1; $count = 0
if (Test-Path -LiteralPath $GpuList) {
    foreach ($l in Get-Content -LiteralPath $GpuList) {
        $parts = $l -split '\|', 2
        if ($parts.Count -lt 2) { continue }
        $count++
        $s = Get-GpuScore $parts[1]
        if ($s -gt $bestScore) { $bestScore = $s; $bestId = $parts[0]; $bestName = $parts[1] }
    }
}

if ($count -eq 0) {
    Write-Host 'No usable graphics chip (Vulkan) was found: the upscaling engine needs one and has no CPU mode.'
    Write-Host 'Update the graphics driver, or use a computer with a graphics chip (most PCs).'
    exit 5
}
if ($WhichGpu) {
    $chosen = if ($Gpu -ge 0) { $Gpu } else { $bestId }
    $strong = if ($bestScore -ge 2) { 'yes' } else { 'no' }
    Write-Host "graphics chips found: $count; chosen: $chosen ($bestName), strong: $strong"
    exit 0
}

$engineArgs = @('-m', $ModelsDir, '-n', $ModelName, '-s', "$Scale")
if ($Gpu -ge 0) { $engineArgs += @('-g', "$Gpu") }
elseif ($count -ge 2 -and $null -ne $bestId) { $engineArgs += @('-g', $bestId); Write-Host "Using graphics chip ${bestId}: $bestName" }
$isFile = -not $InputItem.PSIsContainer
if ($Tta -or (-not $NoTta -and $bestScore -ge 2 -and $isFile -and $ModelName -ne 'upscayl-lite-4x')) {
    $engineArgs += '-x'
    Write-Host 'Extra-accurate mode (TTA) on: about 6 to 8 times slower (-NoTta to skip it).'
}
if ($Format) { $engineArgs += @('-f', $Format) }

# --- Output: next to the input, in an "upscaled" folder, never over an existing file. ---------------
function Get-FreeName([string]$Base, [string]$Ext) {
    $p = "$Base$Ext"; $n = 2
    while (Test-Path -LiteralPath $p) { $p = "$Base-$n$Ext"; $n++ }
    return $p
}
if ($OutputPath) { $out = $OutputPath }
elseif (-not $isFile) { $out = Join-Path $InputItem.FullName 'upscaled' }
else { $out = Join-Path $InputItem.DirectoryName 'upscaled' }

if (-not $isFile) {
    # The engine names the files itself: a folder that already holds results gets a fresh sibling (upscaled-2...).
    if ((Test-Path -LiteralPath $out) -and @(Get-ChildItem -LiteralPath $out -Force).Count -gt 0) {
        $out = Get-FreeName $out.TrimEnd('\', '/') ''
    }
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    & $Bin -i $InputItem.FullName -o $out @engineArgs
} else {
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    $ext = if ($Format) { $Format } else { $InputItem.Extension.TrimStart('.') }
    $out = Get-FreeName (Join-Path $out ("{0}-x{1}" -f $InputItem.BaseName, $Scale)) ".$ext"
    & $Bin -i $InputItem.FullName -o $out @engineArgs
}
if ($LASTEXITCODE -ne 0) { [Console]::Error.WriteLine("The upscaling engine failed (code $LASTEXITCODE)."); exit $LASTEXITCODE }
Write-Host "Done: $out"
