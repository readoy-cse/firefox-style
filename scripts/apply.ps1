# apply.ps1 - Installs src\userChrome.css into the selected Firefox profiles.
#
# Easiest: double-click Apply-Firefox-Style.cmd (an interactive menu opens).
#
# From a terminal:
#   .\Apply-Firefox-Style.cmd                          -> interactive menu
#   .\Apply-Firefox-Style.cmd -List                    -> list profiles only
#   .\Apply-Firefox-Style.cmd -Name all                -> all profiles
#   .\Apply-Firefox-Style.cmd -Name "readoy.cse,readoy_UU"
#
# -Name accepts a profile name (readoy.cse) or a folder name (uMR1u9Yn.Profile 1).
# Exit codes: 0 = success, 1 = error, 2 = cancelled by user.

param(
    [string[]]$Name,
    [switch]$List,
    [string]$ProfilesRoot = (Join-Path $env:APPDATA "Mozilla\Firefox\Profiles")
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib\profiles.ps1")

$root = Split-Path $PSScriptRoot -Parent
$src  = Join-Path $root "src\userChrome.css"
$pref = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'

function Write-Err($msg) { Write-Host "ERROR: $msg" -ForegroundColor Red }

function Show-Profiles($profiles) {
    Write-Host ""
    Write-Host "Firefox profiles:" -ForegroundColor Cyan
    for ($i = 0; $i -lt $profiles.Count; $i++) {
        $p = $profiles[$i]
        $color = if ($p.Style -eq "applied") { "Green" } else { "Gray" }
        Write-Host ("  [{0}] {1,-22} style: {2,-10} folder: {3}" -f ($i + 1), $p.Name, $p.Style, $p.Folder) -ForegroundColor $color
    }
    Write-Host ""
}

function Install-Style($p) {
    $chrome = Join-Path $p.Path "chrome"
    $dest   = Join-Path $chrome "userChrome.css"
    New-Item -ItemType Directory -Force $chrome | Out-Null

    # Keep a backup if the profile already has a different userChrome.css
    $srcHash = (Get-FileHash $src).Hash
    if ((Test-Path $dest) -and ((Get-FileHash $dest).Hash -ne $srcHash)) {
        $bak = "$dest.bak-" + (Get-Date -Format "yyyyMMdd-HHmmss")
        Copy-Item $dest $bak -Force
        Write-Host "    backup of previous CSS: $bak" -ForegroundColor Yellow
    }
    Copy-Item $src $dest -Force

    # Enable userChrome.css support via user.js (added only once)
    $userJs = Join-Path $p.Path "user.js"
    $has = (Test-Path $userJs) -and (Select-String -Path $userJs -Pattern 'legacyUserProfileCustomizations\.stylesheets"\s*,\s*true' -Quiet)
    if (-not $has) {
        if ((Test-Path $userJs) -and ((Get-Item $userJs).Length -gt 0) -and ((Get-Content $userJs -Raw) -notmatch "\n$")) {
            Add-Content -Path $userJs -Value "" -Encoding ASCII
        }
        Add-Content -Path $userJs -Value $pref -Encoding ASCII
    }

    $ok = (Get-FileHash $dest).Hash -eq $srcHash
    if ($ok) { Write-Host ("  OK   {0}  ({1})" -f $p.Name, $p.Folder) -ForegroundColor Green }
    else     { Write-Host ("  FAIL {0}  ({1})" -f $p.Name, $p.Folder) -ForegroundColor Red }
    return $ok
}

# ---------- checks ----------
if (-not (Test-Path $src)) { Write-Err "CSS file not found: $src"; exit 1 }
if (-not (Test-Path $ProfilesRoot)) {
    Write-Err "Firefox profiles folder not found: $ProfilesRoot"
    Write-Host "Install Firefox, open it once, close it, then run this again."
    exit 1
}

$profiles = Get-FxProfiles -ProfilesRoot $ProfilesRoot -CssFile $src
if ($profiles.Count -eq 0) {
    Write-Err "No Firefox profiles found. Open Firefox once, close it, then run this again."
    exit 1
}

if ($List) { Show-Profiles $profiles; exit 0 }

# ---------- choose profiles ----------
$selected = @()
if ($Name) {
    $wanted = @($Name | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($wanted -contains 'all') {
        $selected = $profiles
    } else {
        foreach ($w in $wanted) {
            $hit = @($profiles | Where-Object { $_.Name -eq $w -or $_.Folder -eq $w })
            if ($hit.Count -eq 0) {
                Write-Err "No profile named '$w'."
                Show-Profiles $profiles
                exit 1
            }
            $selected += $hit
        }
    }
} else {
    Show-Profiles $profiles
    Write-Host "Which profiles should get the style?"
    Write-Host "  Number: 1   or several: 1,3   |   A = all   |   Q = quit"
    $answer = Read-Host "Your choice"
    if ($null -eq $answer) { $answer = "" }
    $answer = $answer.Trim()

    if ($answer -match '^[Qq]$' -or $answer -eq "") { Write-Host "Nothing was changed."; exit 2 }
    if ($answer -match '^[Aa]$') {
        $selected = $profiles
    } else {
        foreach ($part in ($answer -split '[,\s]+' | Where-Object { $_ })) {
            $n = 0
            if (-not [int]::TryParse($part, [ref]$n) -or $n -lt 1 -or $n -gt $profiles.Count) {
                Write-Err "'$part' is not a valid number. Enter a number from 1 to $($profiles.Count)."
                exit 1
            }
            $selected += $profiles[$n - 1]
        }
    }
}

$selected = @($selected | Sort-Object Folder -Unique)

# ---------- install ----------
Write-Host ""
Write-Host "Applying style..." -ForegroundColor Cyan
$failed = 0
foreach ($p in $selected) { if (-not (Install-Style $p)) { $failed++ } }

Write-Host ""
if (Get-Process firefox -ErrorAction SilentlyContinue) {
    Write-Host "Firefox is running: close it completely and reopen it to see the style." -ForegroundColor Yellow
} else {
    Write-Host "Now open Firefox."
}
Write-Host "Style not showing? Open about:support -> 'Clear Startup Cache...'"

if ($failed -gt 0) { exit 1 } else { exit 0 }
