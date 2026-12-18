<#
.SYNOPSIS
    Tango Air 一键发布主机固件到云端仓库脚本（Windows PowerShell 5.1）
.EXAMPLE
    .\publish_firmware.ps1 -Channel fire4000_sub0 -Version 2.1.4 -FirmwareFile "D:\path\v2.1.4_Tango.hex" -Notes "优化测距稳定性" -Push
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Channel,

    [Parameter(Mandatory = $true)]
    [string]$Version,

    [Parameter(Mandatory = $true)]
    [string]$FirmwareFile,

    [string]$Notes = "Routine firmware optimization and stability improvements.",

    [string]$SeriesName = "",
    [string]$SubName = "",

    [string]$RepoRoot = $PSScriptRoot,
    [string]$UrlPrefix = "https://raw.githubusercontent.com/181duan0/tangoinnos-firmware/main",

    [switch]$Push
)

if (-not (Test-Path $FirmwareFile)) {
    throw "Firmware file not found: $FirmwareFile"
}
$catalogPath = Join-Path $RepoRoot "catalog.json"
if (-not (Test-Path $catalogPath)) {
    throw "catalog.json not found in $RepoRoot"
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$catalog = [System.IO.File]::ReadAllText($catalogPath, $utf8NoBom) | ConvertFrom-Json

if (-not ($catalog.channels.PSObject.Properties.Name -contains $Channel)) {
    throw "Unknown channel '$Channel'. Check catalog.json channels."
}

$ext = [System.IO.Path]::GetExtension($FirmwareFile).ToLower()
if ($ext -ne '.hex' -and $ext -ne '.bin') {
    throw "Host-only OTA supports .hex or .bin only (got $ext)"
}

$fwDir = Join-Path $RepoRoot ("firmware\" + $Channel)
New-Item -ItemType Directory -Force -Path $fwDir | Out-Null

# Filename carries channel + version so CDN never serves stale cached binary
$cleanVer = $Version.TrimStart('v','V')
$dstName = "${Channel}_v${cleanVer}${ext}"
$dstPath = Join-Path $fwDir $dstName
Copy-Item -Force $FirmwareFile $dstPath

$sha = (Get-FileHash -Path $dstPath -Algorithm SHA256).Hash.ToLower()
$size = (Get-Item $dstPath).Length
$nowStr = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
$dateStr = (Get-Date).ToString("yyyy-MM-dd")
$relUrl = ($UrlPrefix.TrimEnd('/')) + "/firmware/$Channel/$dstName"

$ch = $catalog.channels.$Channel
$ch.enabled = $true
if (-not [string]::IsNullOrWhiteSpace($SeriesName)) { $ch.series_name = $SeriesName }
if (-not [string]::IsNullOrWhiteSpace($SubName))    { $ch.sub_name    = $SubName }
$ch.host.version = $cleanVer
$ch.host.date    = $dateStr
$ch.host.notes   = $Notes
$ch.host.url     = $relUrl
$ch.host.sha256  = $sha
$ch.host.size    = $size

$catalog.updated = $nowStr
[System.IO.File]::WriteAllText($catalogPath, ($catalog | ConvertTo-Json -Depth 6), $utf8NoBom)

Write-Output "========================================"
Write-Output "Published Channel : $Channel"
Write-Output "Version           : $cleanVer ($dateStr)"
Write-Output "File Copied       : $dstPath"
Write-Output "Size / SHA-256    : $size B / $sha"
Write-Output "Download URL      : $relUrl"
Write-Output "========================================"

if ($Push) {
    Push-Location $RepoRoot
    try {
        git add "catalog.json" "firmware/$Channel/$dstName"
        if ($LASTEXITCODE -ne 0) { throw "git add failed with exit code $LASTEXITCODE" }

        git diff --cached --quiet
        if ($LASTEXITCODE -eq 0) {
            Write-Output "No catalog or firmware file changes to commit."
        } elseif ($LASTEXITCODE -eq 1) {
            git commit -m "release($Channel): v$cleanVer"
            if ($LASTEXITCODE -ne 0) { throw "git commit failed with exit code $LASTEXITCODE" }
        } else {
            throw "git diff --cached --quiet failed with exit code $LASTEXITCODE"
        }

        git push -u origin main
        if ($LASTEXITCODE -ne 0) { throw "git push failed with exit code $LASTEXITCODE" }

        Write-Output "Pushed to origin/main!"
        Write-Output "Live Catalog API : https://api.github.com/repos/181duan0/tangoinnos-firmware/contents/catalog.json?ref=main"
    } finally {
        Pop-Location
    }
}
