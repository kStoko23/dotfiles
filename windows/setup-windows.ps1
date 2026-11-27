# Konfiguracja po stronie Windowsa. Uruchom w PowerShellu (bez admina):
#   powershell -ExecutionPolicy Bypass -File \\wsl.localhost\Ubuntu-26.04\home\<login>\dotfiles\windows\setup-windows.ps1
#
# Parametry:
#   -Distro      nazwa dystrybucji (domyślnie Ubuntu-26.04)
#   -DriveLetter litera dysku sieciowego (domyślnie L)

param(
    [string]$Distro = "Ubuntu-26.04",
    [string]$DriveLetter = "L"
)

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Info($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Ok($msg)   { Write-Host "  OK  $msg" -ForegroundColor Green }
function Warn($msg) { Write-Host "  !   $msg" -ForegroundColor Yellow }

# --- .wslconfig ---------------------------------------------------------------
Info ".wslconfig"
$target = Join-Path $env:USERPROFILE ".wslconfig"
$source = Join-Path $here ".wslconfig"
if (Test-Path $target) {
    if ((Get-FileHash $target).Hash -eq (Get-FileHash $source).Hash) {
        Ok "bez zmian"
    } else {
        Copy-Item $target "$target.bak" -Force
        Copy-Item $source $target -Force
        Ok "zaktualizowano (backup: $target.bak)"
    }
} else {
    Copy-Item $source $target
    Ok "skopiowano do $target"
}

# --- Dysk sieciowy do plików Linuxa -----------------------------------------
Info "Dysk sieciowy ${DriveLetter}: -> \\wsl.localhost\$Distro"
if (Get-PSDrive -Name $DriveLetter -ErrorAction SilentlyContinue) {
    Ok "${DriveLetter}: już istnieje – pomijam"
} else {
    net use "${DriveLetter}:" "\\wsl.localhost\$Distro" /persistent:yes | Out-Null
    Ok "zmapowano ${DriveLetter}:"
}

# --- Windows Terminal: profil domyślny --------------------------------------
Info "Windows Terminal"
$wtSettings = Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
if (Test-Path $wtSettings) {
    $json = Get-Content $wtSettings -Raw | ConvertFrom-Json
    $wtProfile = $json.profiles.list | Where-Object { $_.name -eq $Distro } | Select-Object -First 1
    if ($wtProfile) {
        Copy-Item $wtSettings "$wtSettings.bak" -Force
        $json.defaultProfile = $wtProfile.guid
        $wtProfile | Add-Member -NotePropertyName startingDirectory -NotePropertyValue "~" -Force
        $json | ConvertTo-Json -Depth 32 | Set-Content $wtSettings -Encoding UTF8
        Ok "$Distro ustawiony jako domyślny, katalog startowy ~ (backup: settings.json.bak)"
    } else {
        Warn "nie znaleziono profilu '$Distro' – otwórz Terminal raz, żeby go wygenerował, i uruchom skrypt ponownie"
    }
} else {
    Warn "nie znaleziono ustawień Windows Terminal"
}

Info "Gotowe. Uruchom: wsl --shutdown"
