<#
.SYNOPSIS
    Tango Air 交互式固件一键发布向导（支持双击运行或直接把 .hex/.bin 拖到 .bat 图标上）
#>
param(
    [string]$InitialFirmwareFile = ""
)

$ErrorActionPreference = "Stop"

function Normalize-InputPath([string]$Raw) {
    if ([string]::IsNullOrWhiteSpace($Raw)) { return "" }
    $s = $Raw.Trim()
    if ($s.StartsWith("& ")) { $s = $s.Substring(2).Trim() }
    if (($s.StartsWith('"') -and $s.EndsWith('"')) -or ($s.StartsWith("'") -and $s.EndsWith("'"))) {
        if ($s.Length -ge 2) { $s = $s.Substring(1, $s.Length - 2) }
    }
    return $s.Trim()
}

function Read-SafeHost([string]$PromptText) {
    $val = Read-Host $PromptText
    if ($null -eq $val) {
        Write-Host ""
        Write-Host "[退出] 输入已终止，已安全退出。" -ForegroundColor Yellow
        exit 1
    }
    return $val
}

$catalogPath = Join-Path $PSScriptRoot "catalog.json"
if (-not (Test-Path -LiteralPath $catalogPath)) {
    Write-Host "[错误] 未在当前目录找到 catalog.json：$catalogPath" -ForegroundColor Red
    exit 1
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$catalog = [System.IO.File]::ReadAllText($catalogPath, $utf8NoBom) | ConvertFrom-Json
$allChannelNames = $catalog.channels.PSObject.Properties.Name

try { Clear-Host } catch {}
Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "   Tango Air 极简主机 OTA · 云端一键发布助手 (181duan0/tangoinnos-firmware)" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. 选择产品通道
$presets = @{
    "1" = "fire4000_sub0"
    "2" = "fire2000_sub0"
    "3" = "fire8000_sub0"
    "4" = "henrich_env_sub0"
    "5" = "henrich_wind_env_sub0"
    "6" = "daylight_scope_sub0"
    "7" = "fcs_scope_sub0"
}

Write-Host "【第 1 步】请选择要发布的产品通道（可直接输编号或通道名）：" -ForegroundColor Yellow
foreach ($k in @("1","2","3","4","5","6","7")) {
    $chKey = $presets[$k]
    $chObj = $catalog.channels.$chKey
    $curVer = if ($chObj.enabled -and -not [string]::IsNullOrWhiteSpace($chObj.host.version)) { "v$($chObj.host.version)" } else { "暂未发布" }
    $defTag = if ($k -eq "1") { "  <-- 直接回车默认" } else { "" }
    Write-Host ("  [{0}] {1,-22} | {2} - {3} (当前云端: {4}){5}" -f $k, $chKey, $chObj.series_name, $chObj.sub_name, $curVer, $defTag)
}
Write-Host "  [8] 选择其他衍生子系列 (sub1~sub4) 或预留通道 (series_08~series_30)"
Write-Host ""

$channel = ""
while ([string]::IsNullOrWhiteSpace($channel)) {
    $pick = Read-SafeHost "请输入编号 [1-8] 或通道名 (默认 1 = fire4000_sub0)"
    if ([string]::IsNullOrWhiteSpace($pick)) { $pick = "1" }
    $pick = $pick.Trim()

    if ($presets.ContainsKey($pick)) {
        $channel = $presets[$pick]
    } elseif ($pick -eq "8") {
        Write-Host ""
        Write-Host "  常见子系列前缀：fire2000 / fire4000 / fire8000 / henrich_env / henrich_wind_env" -ForegroundColor DarkGray
        Write-Host "  以及 daylight_scope / fcs_scope / series_08 .. series_30（后缀 _sub0 .. _sub4）" -ForegroundColor DarkGray
        $custom = (Read-SafeHost "请输入完整通道名 (例如 fire8000_sub1 或 series_08_sub0)").Trim()
        if ($allChannelNames -contains $custom) {
            $channel = $custom
        } else {
            Write-Host "  [提示] 未找到通道 '$custom'，请核对 catalog.json 后重输。" -ForegroundColor Red
        }
    } elseif ($allChannelNames -contains $pick) {
        $channel = $pick
    } else {
        Write-Host "  [提示] 无效输入 '$pick'，请输入 1~8 或有效的 150 通道名。" -ForegroundColor Red
    }
}

$selObj = $catalog.channels.$channel
$selCurVer = if ($selObj.enabled -and -not [string]::IsNullOrWhiteSpace($selObj.host.version)) { "v$($selObj.host.version)" } else { "暂未发布" }
Write-Host ("  -> 已选通道: {0} ({1} / {2}，当前云端: {3})" -f $channel, $selObj.series_name, $selObj.sub_name, $selCurVer) -ForegroundColor Green
Write-Host ""

# 2. 确认或拖入固件文件
Write-Host "【第 2 步】请直接将 .hex 或 .bin 主机固件拖进本窗口（然后按回车）：" -ForegroundColor Yellow
$fwPath = Normalize-InputPath $InitialFirmwareFile
if (-not [string]::IsNullOrWhiteSpace($fwPath)) {
    $initExt = [System.IO.Path]::GetExtension($fwPath).ToLower()
    if ((Test-Path -LiteralPath $fwPath -PathType Leaf) -and ($initExt -eq ".hex" -or $initExt -eq ".bin")) {
        Write-Host "  已从拖拽参数载入固件: $fwPath" -ForegroundColor Green
        $override = Read-SafeHost "  直接回车使用该文件，或拖入新固件路径替换"
        $overrideClean = Normalize-InputPath $override
        if (-not [string]::IsNullOrWhiteSpace($overrideClean)) {
            $fwPath = $overrideClean
        }
    } else {
        Write-Host "  [提示] 启动传入的文件无效或不是 .hex/.bin：$fwPath" -ForegroundColor Red
        $fwPath = ""
    }
}

while ($true) {
    if ([string]::IsNullOrWhiteSpace($fwPath)) {
        $rawIn = Read-SafeHost "固件文件路径 (.hex / .bin)"
        $fwPath = Normalize-InputPath $rawIn
    }
    if ([string]::IsNullOrWhiteSpace($fwPath)) {
        Write-Host "  [提示] 文件路径不能为空，请拖入固件文件后回车。" -ForegroundColor Red
        continue
    }
    if (-not (Test-Path -LiteralPath $fwPath -PathType Leaf)) {
        Write-Host "  [提示] 找不到文件：$fwPath" -ForegroundColor Red
        $fwPath = ""
        continue
    }
    $ext = [System.IO.Path]::GetExtension($fwPath).ToLower()
    if ($ext -ne ".hex" -and $ext -ne ".bin") {
        Write-Host "  [提示] 极简主机端仅支持 .hex 或 .bin 格式（当前为 $ext）。" -ForegroundColor Red
        $fwPath = ""
        continue
    }
    break
}

$fwName = [System.IO.Path]::GetFileName($fwPath)
$fwSize = (Get-Item -LiteralPath $fwPath).Length
$fwSha = (Get-FileHash -LiteralPath $fwPath -Algorithm SHA256).Hash.ToLower()
Write-Host ("  -> 已锁定固件: {0} ({1} 字节)" -f $fwName, $fwSize) -ForegroundColor Green
Write-Host ""

# 3. 输入版本号（自动尝试从文件名识别）
$suggestedVer = ""
if ($fwName -match '(?i)v?(\d+\.\d+\.\d+)') {
    $suggestedVer = $Matches[1]
} elseif ($fwName -match '(?i)v?(\d+\.\d+)') {
    $suggestedVer = $Matches[1]
}

Write-Host "【第 3 步】请输入发布的版本号（例如 2.1.4）：" -ForegroundColor Yellow
$version = ""
while ([string]::IsNullOrWhiteSpace($version)) {
    if (-not [string]::IsNullOrWhiteSpace($suggestedVer)) {
        $vIn = Read-SafeHost "版本号 (直接回车自动使用 $suggestedVer)"
        if ([string]::IsNullOrWhiteSpace($vIn)) { $vIn = $suggestedVer }
    } else {
        $vIn = Read-SafeHost "版本号 (例如 2.1.4)"
    }
    $vClean = $vIn.Trim().TrimStart('v', 'V')
    if ($vClean -match '^\d+(\.\d+){1,3}$') {
        $version = $vClean
    } else {
        Write-Host "  [提示] 版本号格式无效 '$vIn'，请使用如 2.1.4 的数字格式。" -ForegroundColor Red
    }
}
Write-Host "  -> 发布版本: v$version" -ForegroundColor Green
Write-Host ""

# 4. 更新说明
Write-Host "【第 4 步】请输入更新说明（支持用分号 ; 分隔多条，直接回车用默认说明）：" -ForegroundColor Yellow
$notesIn = Read-SafeHost "更新说明"
if ([string]::IsNullOrWhiteSpace($notesIn)) {
    $notes = "• 固件常规优化与稳定性提升"
} else {
    $parts = $notesIn -split '[;；]' | ForEach-Object { $_.Trim() } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $formatted = foreach ($p in $parts) {
        if ($p.StartsWith("•") -or $p.StartsWith("-") -or $p.StartsWith("*")) { $p } else { "• $p" }
    }
    $notes = $formatted -join "`n"
}

# 5. 发布前核对与确认
Write-Host ""
Write-Host "====================== 发布前最后核对 ======================" -ForegroundColor Cyan
Write-Host ("  目标通道 : {0} ({1} - {2})" -f $channel, $selObj.series_name, $selObj.sub_name)
Write-Host ("  版本变更 : {0}  --->  v{1}" -f $selCurVer, $version)
Write-Host ("  源文件   : {0}" -f $fwPath)
Write-Host ("  大小/SHA : {0} B / {1}" -f $fwSize, $fwSha)
Write-Host "  更新说明 :"
foreach ($line in ($notes -split "`n")) { Write-Host "    $line" }
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$confirm = Read-SafeHost "确认上传并推送到 GitHub 云端？[Y/n，直接回车立即推送]"
if ($confirm.Trim().ToLower() -eq "n" -or $confirm.Trim().ToLower() -eq "no") {
    Write-Host ""
    Write-Host "已取消本次发布，云端与本地均未改动。" -ForegroundColor Yellow
    exit 0
}

Write-Host ""
Write-Host "正在归档固件、更新 catalog.json 并推送至 GitHub..." -ForegroundColor Cyan
try {
    & (Join-Path $PSScriptRoot "publish_firmware.ps1") `
        -Channel $channel `
        -Version $version `
        -FirmwareFile $fwPath `
        -Notes $notes `
        -Push
    if ($LASTEXITCODE -ne 0) {
        throw "publish_firmware.ps1 returned exit code $LASTEXITCODE"
    }
} catch {
    Write-Host ""
    Write-Host "[失败] 发布过程中发生错误：$($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "========================================================================" -ForegroundColor Green
Write-Host "  [发布成功] $channel v$version 已同步上线到 GitHub！" -ForegroundColor Green
Write-Host "  现在可直接在手机端 Tango Air 点击“同步云端”实时拉取更新。" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
exit 0