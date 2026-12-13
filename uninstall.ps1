<#
  uninstall.ps1: remove the OpenRouter setup. Your normal Claude Code, memory and skills are never deleted
  (the shared folders are links; only the links are removed).

    powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 [-ConfigDir <path>] [-KeepConfig]
#>
param(
  [string]$ConfigDir = (Join-Path $env:USERPROFILE '.claude-openrouter'),
  [switch]$KeepConfig
)
$ErrorActionPreference = 'Stop'

foreach ($k in 'Directory\shell\OpenClaude', 'Directory\Background\shell\OpenClaude', 'Drive\shell\OpenClaude') {
  $p = "HKCU:\Software\Classes\$k"
  if (-not (Test-Path "$p\command")) { continue }
  $cmd = (Get-ItemProperty "$p\command").'(default)'
  # only remove entries that belong to THIS install (another install may use a different folder)
  if ($cmd -like "*$(Join-Path $ConfigDir 'openclaude.vbs')*") { Remove-Item $p -Recurse -Force; Write-Host "Removed right-click entry: $k" }
}

if (-not $KeepConfig -and (Test-Path $ConfigDir)) {
  # Remove junctions first (Delete() removes only the link, never the target's files)
  # Only look at the links this installer creates: <config>\* and <config>\skills\*  (no recursion into linked folders)
  $dirs = @(Get-ChildItem $ConfigDir -Force -Directory -ErrorAction SilentlyContinue)
  $skills = Join-Path $ConfigDir 'skills'
  if ((Test-Path $skills) -and (Get-Item $skills).LinkType -ne 'Junction') { $dirs += Get-ChildItem $skills -Force -Directory -ErrorAction SilentlyContinue }
  $dirs | Where-Object { $_.LinkType -eq 'Junction' } | ForEach-Object { $_.Delete(); Write-Host "Removed link: $($_.FullName)" }
  $left = Get-ChildItem $ConfigDir -Force -Recurse -Directory -ErrorAction SilentlyContinue | Where-Object { $_.LinkType }
  if ($left) { throw "Links still present, stopping to protect your files: $($left.FullName -join ', ')" }
  Remove-Item $ConfigDir -Recurse -Force
  Write-Host "Removed $ConfigDir"
}

Write-Host "`nLast step (manual): in VS Code, gear > Profiles > select the OpenRouter profile > Delete."
Write-Host 'Also delete your key at https://openrouter.ai/keys if you no longer need it.'
