param(
  [string]$Godot = "C:\Users\shbn\.local\tools\godot\Godot_v4.4.1-stable_win64_console.exe",
  [string]$Iscc = "C:\Users\shbn\.local\tools\innosetup\ISCC.exe",
  [string]$Project = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
  [switch]$SkipExport,
  [switch]$SkipInstaller
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$build = Join-Path $Project "build"
$dist = Join-Path $Project "dist"
New-Item -ItemType Directory -Force -Path $build, $dist | Out-Null

if (-not $SkipExport) {
  if (-not (Test-Path $Godot)) { throw "Godot not found: $Godot" }
  Push-Location $Project
  try {
    & $Godot --headless --path $Project --export-release "Windows Forward+" "build/EmpireOfKvass-ForwardPlus.exe"
    if ($LASTEXITCODE -ne 0) { throw "Forward+ export failed ($LASTEXITCODE)" }
    & $Godot --headless --path $Project --export-release "Windows GL Compatibility" "build/EmpireOfKvass-GLCompat.exe"
    if ($LASTEXITCODE -ne 0) { throw "GL Compatibility export failed ($LASTEXITCODE)" }
  } finally { Pop-Location }
}

@"
Empire of Kvass
- EmpireOfKvass-ForwardPlus.exe: для современных GPU (Vulkan / Forward+)
- EmpireOfKvass-GLCompat.exe: для старых GPU и ноутбуков (OpenGL 3.3 / ANGLE)
Установщик выбирает рекомендованный вариант по видеокарте и пишет настройки в %APPDATA%\Godot\app_userdata\Empire of Kvass\settings.cfg (только если файла ещё нет).
"@ | Set-Content -Encoding UTF8 (Join-Path $build "README.txt")

if (-not $SkipInstaller) {
  if (-not (Test-Path $Iscc)) { throw "ISCC not found: $Iscc" }
  & $Iscc (Join-Path $Project "installer\EmpireOfKvass.iss")
  if ($LASTEXITCODE -ne 0) { throw "ISCC failed ($LASTEXITCODE)" }
}

Write-Output "OK: build=$build dist=$dist"
