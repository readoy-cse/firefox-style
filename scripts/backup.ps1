# backup.ps1 - Copies userChrome.css from a Firefox profile into this project's src\ folder.
# Run it after editing the CSS inside a profile, before git commit.
#
#   .\Backup-Firefox-Style.cmd                   -> from the profile with the newest CSS
#   .\Backup-Firefox-Style.cmd -Name readoy.cse  -> from a specific profile
#
# Exit codes: 0 = success, 1 = error.

param(
    [string]$Name,
    [string]$ProfilesRoot = (Join-Path $env:APPDATA "Mozilla\Firefox\Profiles")
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib\profiles.ps1")

$root = Split-Path $PSScriptRoot -Parent
$dest = Join-Path $root "src\userChrome.css"

$profiles = @(Get-FxProfiles -ProfilesRoot $ProfilesRoot -CssFile $dest |
    Where-Object { Test-Path (Join-Path $_.Path "chrome\userChrome.css") })

if ($profiles.Count -eq 0) {
    Write-Host "ERROR: no profile has a userChrome.css." -ForegroundColor Red
    exit 1
}

if ($Name) {
    $pick = @($profiles | Where-Object { $_.Name -eq $Name -or $_.Folder -eq $Name })
    if ($pick.Count -eq 0) {
        Write-Host "ERROR: no profile named '$Name' has a userChrome.css." -ForegroundColor Red
        exit 1
    }
    $pick = $pick[0]
} else {
    $pick = $profiles |
        Sort-Object { (Get-Item (Join-Path $_.Path "chrome\userChrome.css")).LastWriteTime } -Descending |
        Select-Object -First 1
}

$file = Join-Path $pick.Path "chrome\userChrome.css"
if ((Test-Path $dest) -and ((Get-FileHash $dest).Hash -eq (Get-FileHash $file).Hash)) {
    Write-Host "No changes - src\userChrome.css is already up to date." -ForegroundColor Green
    Write-Host "  source: $($pick.Name)  ($($pick.Folder))"
    exit 0
}

New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
Copy-Item $file $dest -Force
Write-Host "Backed up: $($pick.Name)  ($($pick.Folder))  ->  src\userChrome.css" -ForegroundColor Green
Write-Host ""
Write-Host "To save it on GitHub:"
Write-Host "  git add ."
Write-Host "  git commit -m `"update firefox style`""
Write-Host "  git push"
exit 0
