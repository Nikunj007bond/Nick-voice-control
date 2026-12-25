<#
.SYNOPSIS
    Fast, resilient one-line installer for Nick Voice Control (Windows 10/11).
    Downloads the official compiled NickSetup installer from GitHub Releases -
    no Python, no source code, no API rate limit, and no admin prompt required.

.EXAMPLE
    irm https://raw.githubusercontent.com/Nikunj007bond/Nick-voice-control/main/install.ps1 | iex
#>
param(
    [switch]$NoLaunch,
    [switch]$NoStartup,
    [switch]$InstallWispr,
    [switch]$KeepInstaller
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$Repo = "Nikunj007bond/Nick-voice-control"
$KnownHashes = @{
    "NickSetup-v1.0.exe" = "125BADCABD1F57112CB5D88491796288A075B3CE3A0B2380D5B1EED376568DFD"
}
$WisprWingetId = "XP88W11PJ2V0T8"
$UserAgent = "Nick-Installer/1.1"
$TotalTimer = [System.Diagnostics.Stopwatch]::StartNew()

function Test-WisprInstalled {
    $paths = @(
        "$env:LOCALAPPDATA\WisprFlow\Wispr Flow.exe",
        "$env:LOCALAPPDATA\Programs\WisprFlow\Wispr Flow.exe",
        "$env:LOCALAPPDATA\Programs\wispr-flow\Wispr Flow.exe",
        "$env:ProgramFiles\WisprFlow\Wispr Flow.exe"
    )
    foreach ($p in $paths) {
        if (Test-Path $p) { return $true }
    }
    return [bool](Get-Process -Name "*Wispr*" -ErrorAction SilentlyContinue)
}

function Get-LatestReleaseAsset {
    param([string]$RepoSlug)

    # Fast path: GitHub web redirect (0.5s, avoids 60 req/hr REST API rate limit)
    try {
        $req = [System.Net.HttpWebRequest]::Create("https://github.com/$RepoSlug/releases/latest")
        $req.Method = "HEAD"
        $req.AllowAutoRedirect = $false
        $req.UserAgent = $UserAgent
        $req.Timeout = 10000
        $resp = $req.GetResponse()
        $loc = $resp.Headers["Location"]
        $resp.Close()
        if ($loc -match "/releases/tag/([^/?#]+)$") {
            $tag = $Matches[1]
            $ver = $tag.TrimStart("v")
            $name = "NickSetup-v$ver.exe"
            $url = "https://github.com/$RepoSlug/releases/download/$tag/$name"
            # Verify asset exists via HEAD (no download)
            $check = [System.Net.HttpWebRequest]::Create($url)
            $check.Method = "HEAD"
            $check.AllowAutoRedirect = $true
            $check.UserAgent = $UserAgent
            $check.Timeout = 10000
            $cr = $check.GetResponse()
            $size = $cr.ContentLength
            $cr.Close()
            return [PSCustomObject]@{ name = $name; url = $url; size = $size; tag = $tag }
        }
    } catch {}

    # Fallback: GitHub REST API (handles unusual asset filenames)
    $headers = @{ "User-Agent" = $UserAgent }
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$RepoSlug/releases/latest" -Headers $headers -UseBasicParsing -TimeoutSec 15
    $asset = $release.assets | Where-Object { $_.name -like "NickSetup-*.exe" } | Select-Object -First 1
    if (-not $asset) {
        throw "Could not find NickSetup-*.exe in the latest release."
    }
    return [PSCustomObject]@{ name = $asset.name; url = $asset.browser_download_url; size = $asset.size; tag = $release.tag_name }
}

function Invoke-FastDownload {
    param(
        [string]$Url,
        [string]$OutFile
    )
    $hasCurl = [bool](Get-Command curl.exe -ErrorAction SilentlyContinue)
    $interactive = $false
    try { $interactive = -not [Console]::IsOutputRedirected } catch {}

    if ($hasCurl) {
        $curlArgs = @("-fL", "--retry", "3", "--retry-delay", "2", "--retry-connrefused", "--connect-timeout", "15", "-A", $UserAgent, "-o", $OutFile)
        if ($interactive) {
            $curlArgs += "--progress-bar"
        } else {
            $curlArgs += "-sS"
        }
        $curlArgs += $Url
        & curl.exe @curlArgs
        if ($LASTEXITCODE -eq 0 -and (Test-Path $OutFile)) {
            return
        }
        Write-Host "[!] curl download failed (exit $LASTEXITCODE); falling back to PowerShell..." -ForegroundColor Yellow
    }

    Invoke-WebRequest -Uri $Url -OutFile $OutFile -Headers @{ "User-Agent" = $UserAgent } -UseBasicParsing
}

Write-Host ""
Write-Host "=== Nick Voice Control Installer ===" -ForegroundColor Cyan

# [1/5] OS + Wispr Flow check
if ($env:OS -ne "Windows_NT") {
    throw "Nick only supports Windows 10 / 11 (64-bit)."
}
$hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (Test-WisprInstalled) {
    Write-Host "[1/5] Wispr Flow detected." -ForegroundColor Green
} elseif ($InstallWispr -and $hasWinget) {
    Write-Host "[1/5] Installing Wispr Flow via winget (Microsoft Store)..." -ForegroundColor Cyan
    winget install --id $WisprWingetId --source msstore --accept-package-agreements --accept-source-agreements
} else {
    Write-Host "[1/5] Wispr Flow not detected (recommended for hands-free dictation)." -ForegroundColor Yellow
    Write-Host "      Install from: https://wisprflow.ai/" -ForegroundColor Yellow
    if ($hasWinget) {
        Write-Host "      Or run: winget install --id $WisprWingetId --source msstore" -ForegroundColor Yellow
    }
}

# [2/5] Resolve latest release (no GitHub API rate limit)
Write-Host "[2/5] Checking latest Nick release..." -ForegroundColor Cyan
$Asset = Get-LatestReleaseAsset -RepoSlug $Repo
$SizeMB = if ($Asset.size -gt 0) { [math]::Round($Asset.size / 1MB, 1) } else { 0 }

$TempDir = Join-Path $env:TEMP "nick-install"
New-Item -ItemType Directory -Force -Path $TempDir | Out-Null
$InstallerPath = Join-Path $TempDir $Asset.name
$ExpectedHash = $KnownHashes[$Asset.name]

# [3/5] Download with progress bar, retries & verified-cache reuse
$NeedDownload = $true
if ((Test-Path $InstallerPath) -and $ExpectedHash) {
    $CachedHash = (Get-FileHash -Path $InstallerPath -Algorithm SHA256).Hash
    if ($CachedHash -eq $ExpectedHash) {
        $NeedDownload = $false
        Write-Host "[3/5] Reusing cached & verified $($Asset.name)." -ForegroundColor Green
    }
}

if ($NeedDownload) {
    $SizeLabel = if ($SizeMB -gt 0) { " ($SizeMB MB)" } else { "" }
    Write-Host "[3/5] Downloading $($Asset.name)$SizeLabel..." -ForegroundColor Cyan
    $DlTimer = [System.Diagnostics.Stopwatch]::StartNew()
    Invoke-FastDownload -Url $Asset.url -OutFile $InstallerPath
    $DlTimer.Stop()
    $DlSec = [math]::Max(0.1, $DlTimer.Elapsed.TotalSeconds)
    if ($SizeMB -gt 0) {
        $Speed = [math]::Round($SizeMB / $DlSec, 1)
        Write-Host "      Downloaded in $([math]::Round($DlSec, 1))s ($Speed MB/s)." -ForegroundColor DarkGray
    }
}

if ($ExpectedHash) {
    $ActualHash = (Get-FileHash -Path $InstallerPath -Algorithm SHA256).Hash
    if ($ActualHash -ne $ExpectedHash) {
        Remove-Item -Force $InstallerPath -ErrorAction SilentlyContinue
        throw "SHA-256 mismatch! Expected $ExpectedHash, got $ActualHash."
    }
    Write-Host "      SHA-256 verified." -ForegroundColor Green
}

# [4/5] Stop running Nick (only after verified download) & run silent per-user install
Get-Process -Name "Nick" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 350

$Tasks = if ($NoStartup) { "desktopicon,commandsicon" } else { "desktopicon,commandsicon,startup" }
Write-Host "[4/5] Installing Nick (per-user, no admin required)..." -ForegroundColor Cyan
$Proc = Start-Process -FilePath $InstallerPath -ArgumentList "/VERYSILENT /NORESTART /SUPPRESSMSGBOXES /TASKS=`"$Tasks`"" -Wait -PassThru
if ($Proc.ExitCode -ne 0) {
    throw "Installer exited with code $($Proc.ExitCode)."
}

# Save searchable Command Sheet to Documents
$AppDir = Join-Path $env:LOCALAPPDATA "Programs\Nick"
$AppExe = Join-Path $AppDir "Nick.exe"
$DocsCmd = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "Nick Commands.html"
$BundledCmd = Join-Path $AppDir "_internal\COMMANDS.html"
if (Test-Path $BundledCmd) {
    Copy-Item -Force $BundledCmd $DocsCmd
} else {
    try {
        Invoke-WebRequest -Uri "https://raw.githubusercontent.com/$Repo/main/COMMANDS.html" -OutFile $DocsCmd -UseBasicParsing -TimeoutSec 10
    } catch {}
}

if (-not $KeepInstaller) {
    Remove-Item -Force $InstallerPath -ErrorAction SilentlyContinue
}

# [5/5] Detached launch (survives AI agent shells & terminal close) + quick health check
$ModelDir = Join-Path $env:LOCALAPPDATA "Nick\models"
$HasModel = (Test-Path $ModelDir) -and ([bool](Get-ChildItem $ModelDir -ErrorAction SilentlyContinue))
$LogPath = Join-Path $env:LOCALAPPDATA "Nick\nick.log"
$LogLinesBefore = if (Test-Path $LogPath) { (Get-Content $LogPath).Count } else { 0 }

if (-not $NoLaunch -and (Test-Path $AppExe)) {
    Write-Host "[5/5] Launching Nick..." -ForegroundColor Cyan
    try {
        # Explorer-owned launch stays alive even if invoked from an AI shell Job Object
        Start-Process -FilePath "explorer.exe" -ArgumentList "`"$AppExe`"" | Out-Null
    } catch {
        Start-Process -FilePath $AppExe -WorkingDirectory $AppDir | Out-Null
    }

    $Deadline = (Get-Date).AddSeconds($(if ($HasModel) { 10 } else { 5 }))
    $Ready = $false
    while ((Get-Date) -lt $Deadline) {
        Start-Sleep -Milliseconds 500
        if (Test-Path $LogPath) {
            $Lines = Get-Content $LogPath
            if ($Lines.Count -gt $LogLinesBefore) {
                $NewLines = $Lines[$LogLinesBefore..($Lines.Count - 1)]
                if ($NewLines -match 'Listening for "nick"') {
                    $Ready = $true
                    break
                }
            }
        }
    }

    $Running = [bool](Get-Process -Name "Nick" -ErrorAction SilentlyContinue)
    if ($Ready) {
        Write-Host "      Nick is running and listening for ""nick""!" -ForegroundColor Green
    } elseif ($Running -and -not $HasModel) {
        Write-Host "      Nick is running! First launch downloads the ~40 MB offline wake model (~20-30s)." -ForegroundColor Green
    } elseif ($Running) {
        Write-Host "      Nick is running (still initializing wake engine)." -ForegroundColor Green
    } else {
        Write-Host "      Install finished! Open Nick from the Desktop shortcut to start." -ForegroundColor Yellow
    }
} else {
    Write-Host "[5/5] Install complete (launch skipped)." -ForegroundColor Green
}

$TotalTimer.Stop()
Write-Host ""
Write-Host "Installed in $([math]::Round($TotalTimer.Elapsed.TotalSeconds, 1))s" -ForegroundColor Cyan
Write-Host "  App            -> $AppExe"
Write-Host "  Command Sheet  -> $DocsCmd"
Write-Host "  Ctrl + Alt + N -> Show / hide Nick pill"
Write-Host "  Ctrl + Alt + P -> Pause / resume Nick"
Write-Host "  Free vs Pro    -> https://github.com/$Repo/blob/main/PLANS.md"
Write-Host "  Try Pro free   -> Open Settings (gear icon) > License > click Try"
Write-Host ""
