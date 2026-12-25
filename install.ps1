<#
.SYNOPSIS
    One-line installer for Nick Voice Control (Windows 10/11).
    Downloads the official compiled NickSetup installer from GitHub Releases —
    no Python, no source code, and no admin prompt required.

.EXAMPLE
    irm https://raw.githubusercontent.com/Nikunj007bond/Nick-voice-control/main/install.ps1 | iex
#>
param(
    [switch]$NoLaunch,
    [switch]$NoStartup
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
$Repo = "Nikunj007bond/Nick-voice-control"
$KnownV1Hash = "125BADCABD1F57112CB5D88491796288A075B3CE3A0B2380D5B1EED376568DFD"

Write-Host ""
Write-Host "=== Nick Voice Control Installer ===" -ForegroundColor Cyan

# 1. OS check
if ($env:OS -ne "Windows_NT") {
    throw "Nick only supports Windows 10 / 11 (64-bit)."
}

# 2. Check Wispr Flow (recommended companion for hands-free dictation)
$WisprFound = $false
$WisprPaths = @(
    "$env:LOCALAPPDATA\WisprFlow\Wispr Flow.exe",
    "$env:LOCALAPPDATA\Programs\WisprFlow\Wispr Flow.exe",
    "$env:LOCALAPPDATA\Programs\wispr-flow\Wispr Flow.exe",
    "$env:ProgramFiles\WisprFlow\Wispr Flow.exe"
)
foreach ($p in $WisprPaths) {
    if (Test-Path $p) { $WisprFound = $true; break }
}
if (-not $WisprFound) {
    $wp = Get-Process -Name "*Wispr*" -ErrorAction SilentlyContinue
    if ($wp) { $WisprFound = $true }
}
if (-not $WisprFound) {
    Write-Host "[!] Wispr Flow not detected. Nick works best with Wispr Flow (Ctrl+Win+Space)." -ForegroundColor Yellow
    Write-Host "    Install it from: https://wisprflow.ai/" -ForegroundColor Yellow
} else {
    Write-Host "[OK] Wispr Flow detected." -ForegroundColor Green
}

# 3. Fetch latest release installer from GitHub Releases
Write-Host "[..] Fetching latest release from github.com/$Repo..." -ForegroundColor Cyan
$Headers = @{ "User-Agent" = "Nick-Installer/1.0" }
$Release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $Headers -UseBasicParsing
$Asset = $Release.assets | Where-Object { $_.name -like "NickSetup-*.exe" } | Select-Object -First 1
if (-not $Asset) {
    throw "Could not find NickSetup-*.exe in the latest release."
}

$TempDir = Join-Path $env:TEMP "nick-install"
New-Item -ItemType Directory -Force -Path $TempDir | Out-Null
$InstallerPath = Join-Path $TempDir $Asset.name

Write-Host "[..] Downloading $($Asset.name) ($([math]::Round($Asset.size / 1MB, 1)) MB)..." -ForegroundColor Cyan
if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
    & curl.exe -fsSL -A "Nick-Installer/1.0" -o $InstallerPath $Asset.browser_download_url
    if ($LASTEXITCODE -ne 0) { Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $InstallerPath -Headers $Headers -UseBasicParsing }
} else {
    Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $InstallerPath -Headers $Headers -UseBasicParsing
}

# 4. Integrity check for v1.0
if ($Asset.name -eq "NickSetup-v1.0.exe") {
    $ActualHash = (Get-FileHash -Path $InstallerPath -Algorithm SHA256).Hash
    if ($ActualHash -ne $KnownV1Hash) {
        Remove-Item -Force $InstallerPath -ErrorAction SilentlyContinue
        throw "SHA-256 mismatch! Expected $KnownV1Hash, got $ActualHash."
    }
    Write-Host "[OK] SHA-256 verified." -ForegroundColor Green
}

# 5. Stop any running Nick.exe so upgrade overwrites cleanly
Get-Process -Name "Nick" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 400

# 6. Run silent per-user Inno Setup installer (no UAC admin prompt needed)
$Tasks = if ($NoStartup) { "desktopicon,commandsicon" } else { "desktopicon,commandsicon,startup" }
Write-Host "[..] Installing Nick (per-user, no admin required)..." -ForegroundColor Cyan
$Proc = Start-Process -FilePath $InstallerPath -ArgumentList "/VERYSILENT /NORESTART /SUPPRESSMSGBOXES /TASKS=`"$Tasks`"" -Wait -PassThru
if ($Proc.ExitCode -ne 0) {
    throw "Installer exited with code $($Proc.ExitCode)."
}

# 7. Save searchable Command Sheet to Documents
$AppDir = Join-Path $env:LOCALAPPDATA "Programs\Nick"
$AppExe = Join-Path $AppDir "Nick.exe"
$DocsCmd = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "Nick Commands.html"
$BundledCmd = Join-Path $AppDir "_internal\COMMANDS.html"
if (Test-Path $BundledCmd) {
    Copy-Item -Force $BundledCmd $DocsCmd
} else {
    try {
        Invoke-WebRequest -Uri "https://raw.githubusercontent.com/$Repo/main/COMMANDS.html" -OutFile $DocsCmd -UseBasicParsing
    } catch {}
}

# 8. Clean up temp download
Remove-Item -Force $InstallerPath -ErrorAction SilentlyContinue

Write-Host "[OK] Nick installed to: $AppExe" -ForegroundColor Green
Write-Host "[OK] Command Sheet saved to: $DocsCmd" -ForegroundColor Green

# 9. Launch Nick (first run auto-downloads ~40 MB offline Vosk wake model)
if (-not $NoLaunch -and (Test-Path $AppExe)) {
    Write-Host "[..] Launching Nick (first launch downloads ~40 MB offline wake model)..." -ForegroundColor Cyan
    Start-Process -FilePath $AppExe -WorkingDirectory $AppDir
    Write-Host "[OK] Nick is starting! Say 'Nick' followed by a command." -ForegroundColor Green
}

Write-Host ""
Write-Host "Quick shortcuts:" -ForegroundColor Cyan
Write-Host "  Ctrl + Alt + N  -> Show / hide Nick pill"
Write-Host "  Ctrl + Alt + P  -> Pause / resume Nick"
Write-Host "  Free vs Pro     -> https://github.com/$Repo/blob/main/PLANS.md"
Write-Host "  Try Pro free    -> Open Settings (gear icon) > License > click Try"
Write-Host ""
