# --- CONFIGURATION & ADMIN CHECK ---
$ErrorActionPreference = "Stop"

# Auto-restart with Administrator privileges
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

Clear-Host
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "    DEADLOCK - AUTO-PATH & FOV FIXER      " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# --- PROCESS CHECK ---
$processList = "deadlock", "project8", "citadel"
$running = Get-Process -Name $processList -ErrorAction SilentlyContinue

if ($running) {
    Write-Host "[!] GAME RUNNING" -ForegroundColor Red
    Write-Host "Deadlock is active. Please close it so I can tweak the files." -ForegroundColor Yellow
    
    while (Get-Process -Name $processList -ErrorAction SilentlyContinue) {
        Write-Host "Waiting for game to close..." -ForegroundColor Gray
        Start-Sleep -Seconds 3
    }
    Write-Host "[+] Game closed. Let's get to work." -ForegroundColor Green
}

# --- AUTOMATIC FILE SEARCH ---
$fileName = "gameinfo.gi"
$subPath = "steamapps\common\Deadlock\game\citadel\$fileName"
$potentialPaths = @(
    "C:\Program Files (x86)\Steam\$subPath",
    "C:\SteamLibrary\$subPath"
)

$drives = Get-PSDrive -PSProvider FileSystem
foreach ($drive in $drives) {
    $potentialPaths += "$($drive.Root)SteamLibrary\$subPath"
}

$filePath = $null
foreach ($path in ($potentialPaths | Select-Object -Unique)) {
    if (Test-Path $path) {
        $filePath = $path
        break
    }
}

if ($null -eq $filePath) {
    Write-Host "`n[?] I couldn't find your game folder automatically." -ForegroundColor Yellow
    $filePath = Read-Host "Please paste the full path to your gameinfo.gi"
    $filePath = $filePath.Replace('"', '')
}

if (-not (Test-Path $filePath)) {
    Write-Host "Fatal Error: File not found. Script aborted." -ForegroundColor Red
    pause
    exit
}

Write-Host "`n[+] Found it: $filePath" -ForegroundColor Gray

# --- FOV SELECTION ---
$fovMap = @{
    "70"  = "1.33"; "75"  = "1.56"; "80"  = "1.75"; "85"  = "2.0";
    "90"  = "2.15"; "100" = "2.49"; "110" = "3.0";  "120" = "3.5"
}

Write-Host "`n[1] SELECT YOUR FOV" -ForegroundColor Yellow
Write-Host "Options: 70, 75, 80, 85, 90, 100, 110 (Default), 120"
$userFov = Read-Host "Desired FOV"
if ([string]::IsNullOrWhiteSpace($userFov)) { $userFov = "110" }

if (-not $fovMap.ContainsKey($userFov)) {
    Write-Host "Not on the list! Falling back to 110." -ForegroundColor Gray
    $userFov = "110"
}
$aspectRatioValue = $fovMap[$userFov]

# --- PERFORMANCE OPTION ---
Write-Host "`n[2] PERFORMANCE BOOSTS" -ForegroundColor Yellow
$optPerf = Read-Host "Add Network & Visibility optimizations? (Y/N)"

# --- MODIFICATION ---
$content = Get-Content $filePath -Raw
# Normalisation des retours à la ligne pour le traitement
$content = $content -replace "`r`n", "`n"

# Modification de l'Aspect Ratio
if ($content -match "r_aspectratio") {
    Write-Host "[!] Updating existing r_aspectratio..." -ForegroundColor Yellow
    $content = $content -replace '"r_aspectratio"\s+"[\d\.]+"', "`"r_aspectratio`"`t`t`"$aspectRatioValue`""
} else {
    Write-Host "[+] Adding r_aspectratio after speaker_config..." -ForegroundColor Green
    $pattern = '("speaker_config"\s*\{[^}]*?\})'
    $replacement = "`$1`n`t`t`"r_aspectratio`"`t`t`"$aspectRatioValue`""
    $content = $content -replace $pattern, $replacement
}

# Injection des Bonus Perf
if ($optPerf -eq "Y" -or $optPerf -eq "y") {
    $bonus = "`t`t`"cl_updaterate`"`t`t`"128`"`n`t`t`"cl_interp_ratio`"`t`t`"1`"`n`t`t`"engine_no_focus_sleep`"`t`t`"0`"`n`t`t`"r_drawtracers_firstperson`"`t`t`"0`""
    if ($content -notmatch "cl_updaterate") {
        $content = $content -replace '("r_add_views_in_pre_output"\s+"1")', "`$1`n$bonus"
        Write-Host "[+] Boosts injected." -ForegroundColor Green
    }
}

# Rétablir les retours à la ligne Windows standards
$content = $content -replace "`n", "`r`n"

# --- SAVE ---
try {
    # Backup
    Copy-Item $filePath "$filePath.bak" -Force
    
    # Sauvegarde en UTF8 sans BOM (Crucial pour éviter la corruption Source 2)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($filePath, $content, $utf8NoBom)

    Write-Host "`n==========================================" -ForegroundColor Cyan
    Write-Host " DONE! FOV set to $userFov." -ForegroundColor Green
    Write-Host " Backup saved as gameinfo.gi.bak" -ForegroundColor Gray
    Write-Host "==========================================" -ForegroundColor Cyan
} catch {
    Write-Host "Error writing to file: $($_.Exception.Message)" -ForegroundColor Red
}

pause