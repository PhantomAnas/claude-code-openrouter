<#
  install.ps1: run Claude Code (VS Code extension + CLI) on OpenRouter models, in a separate
  VS Code profile, without touching your normal Claude Code login.

  Run from the repo folder:
    powershell -ExecutionPolicy Bypass -File .\install.ps1

  Options:
    -ApiKey "sk-or-v1-..."   OpenRouter key (asked interactively if omitted; reuses existing .env on re-install)
    -ConfigDir <path>        where the separate Claude config lives (default: %USERPROFILE%\.claude-openrouter)
    -ProfileName <name>      VS Code profile name (default: OpenRouter)
    -Model <id>              main model (default: nvidia/nemotron-3-ultra-550b-a55b:free)
    -FastModel <id>          background/"haiku" model (default: nvidia/nemotron-3.5-super-vl:free)
    -ExtensionVersion <ver>  Claude Code extension version to pin (default: the one you already have, else latest)
    -NoVSCode                skip the VS Code profile (terminal-only setup)
    -NoContextMenu           don't add "Open with OpenClaude" to the folder right-click menu
    -NoShareMemory           don't share memory/chat history with your normal Claude Code
    -NoSkills                don't link your existing skills
    -SkipTest                don't test the model at the end (saves 1 free request)
#>
param(
  [string]$ApiKey,
  [string]$ConfigDir = (Join-Path $env:USERPROFILE '.claude-openrouter'),
  [string]$ProfileName = 'OpenRouter',
  [string]$Model = 'nvidia/nemotron-3-ultra-550b-a55b:free',
  [string]$FastModel = 'nvidia/nemotron-3.5-super-vl:free',
  [string]$ExtensionVersion,
  [switch]$NoVSCode,
  [switch]$NoContextMenu,
  [switch]$NoShareMemory,
  [switch]$NoSkills,
  [switch]$SkipTest
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$utf8 = New-Object Text.UTF8Encoding $false
function Step($t) { Write-Host "`n== $t" -ForegroundColor Cyan }
function Ok($t) { Write-Host "   OK  $t" -ForegroundColor Green }
function Warn($t) { Write-Host "   !!  $t" -ForegroundColor Yellow }
function Write-Utf8($path, $text) { [IO.File]::WriteAllText($path, $text, $utf8) }

# ---------------------------------------------------------------- 1. API key
Step 'OpenRouter API key'
$envFile = Join-Path $ConfigDir '.env'
if (-not $ApiKey -and (Test-Path $envFile)) {
  $line = Get-Content $envFile | Where-Object { $_ -match '^\s*OPENROUTER_API_KEY\s*=' } | Select-Object -First 1
  if ($line) { $ApiKey = ($line -split '=', 2)[1].Trim(); Ok 'Reusing the key already in .env' }
}
if (-not $ApiKey) {
  Write-Host '   Create a key at https://openrouter.ai/keys and paste it here (input is hidden).'
  $sec = Read-Host '   OpenRouter key' -AsSecureString
  $ApiKey = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
}
$ApiKey = $ApiKey.Trim()
try {
  $info = (Invoke-RestMethod 'https://openrouter.ai/api/v1/key' -Headers @{ Authorization = "Bearer $ApiKey" }).data
  Ok ("Key works. Free tier: {0}. Free requests today: {1}/{2}" -f $info.is_free_tier, $info.free_model_daily_requests.used, $info.free_model_daily_requests.limit)
} catch { throw "OpenRouter rejected the key: $($_.Exception.Message)" }

# ---------------------------------------------------------------- 2. Config folder
Step "Config folder: $ConfigDir"
New-Item -ItemType Directory -Force $ConfigDir | Out-Null
foreach ($f in 'get-key.ps1', 'fix-models.ps1', 'claude-or.cmd', 'Fix OpenClaude.cmd') { Copy-Item (Join-Path $repo "src\$f") $ConfigDir -Force }
Copy-Item (Join-Path $repo 'FIX-GUIDE.md') $ConfigDir -Force
Write-Utf8 $envFile "# OpenRouter key used by Claude Code (OpenRouter setup). Replace the value to change keys.`r`nOPENROUTER_API_KEY=$ApiKey`r`n"
Ok '.env written (the key is stored only here)'

$settingsPath = Join-Path $ConfigDir 'settings.json'
if (Test-Path $settingsPath) { Copy-Item $settingsPath "$settingsPath.bak" -Force; Warn 'Existing settings.json backed up to settings.json.bak' }
$helper = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + ((Join-Path $ConfigDir 'get-key.ps1') -replace '\\', '/') + '"'
$settings = [ordered]@{
  apiKeyHelper = $helper
  env = [ordered]@{
    ANTHROPIC_BASE_URL               = 'https://openrouter.ai/api'
    ANTHROPIC_MODEL                  = $Model
    ANTHROPIC_DEFAULT_OPUS_MODEL     = $Model
    ANTHROPIC_DEFAULT_SONNET_MODEL   = $Model
    ANTHROPIC_DEFAULT_HAIKU_MODEL    = $FastModel
    CLAUDE_CODE_SUBAGENT_MODEL       = $Model
    DISABLE_AUTOUPDATER              = '1'
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = '1'
  }
}
Write-Utf8 $settingsPath ($settings | ConvertTo-Json -Depth 5)
Ok "settings.json written (model: $Model)"

# ---------------------------------------------------------------- 3. Shared memory + skills
$mainClaude = Join-Path $env:USERPROFILE '.claude'
if (-not $NoShareMemory) {
  Step 'Share memory and chat history with normal Claude Code'
  $proj = Join-Path $ConfigDir 'projects'; $target = Join-Path $mainClaude 'projects'
  New-Item -ItemType Directory -Force $target | Out-Null
  $item = Get-Item $proj -ErrorAction SilentlyContinue
  if ($item -and $item.LinkType -eq 'Junction') { Ok 'Already linked' }
  elseif ($item -and (Get-ChildItem $proj -Force | Measure-Object).Count -gt 0) { Warn "$proj already has its own files; left as is (not shared)" }
  else {
    if ($item) { $item.Delete() }
    New-Item -ItemType Junction -Path $proj -Target $target | Out-Null; Ok "projects -> $target"
  }
}
if (-not $NoSkills) {
  Step 'Link existing skills'
  $skillsDir = Join-Path $ConfigDir 'skills'
  $si = Get-Item $skillsDir -ErrorAction SilentlyContinue
  if ($si -and $si.LinkType -eq 'Junction') { $si.Delete() }
  New-Item -ItemType Directory -Force $skillsDir | Out-Null
  $found = @()
  $userSkills = Join-Path $mainClaude 'skills'
  if (Test-Path $userSkills) {
    # your own skills: ~/.claude/skills/<name>/SKILL.md
    $found += Get-ChildItem $userSkills -Directory | Where-Object { $_.Name -notlike '.*' -and $_.Name -ne 'synced' -and (Test-Path (Join-Path $_.FullName 'SKILL.md')) }
    # skills synced from a claude.ai account (only those that work without Claude apps/connectors)
    $bucket = Get-ChildItem (Join-Path $userSkills 'synced') -Directory -ErrorAction SilentlyContinue | Where-Object Name -notlike '.*' | Select-Object -First 1
    if ($bucket) {
      $found += Get-ChildItem $bucket.FullName -Directory | Where-Object { $_.Name -in 'pdf', 'docx', 'xlsx', 'pptx', 'skill-creator' -and (Test-Path (Join-Path $_.FullName 'SKILL.md')) }
    }
  }
  foreach ($s in $found) {
    $link = Join-Path $skillsDir $s.Name
    $old = Get-Item $link -ErrorAction SilentlyContinue
    if ($old) { if ($old.LinkType -eq 'Junction') { $old.Delete() } else { Warn "skills\$($s.Name) exists and is not a link; skipped"; continue } }
    New-Item -ItemType Junction -Path $link -Target $s.FullName | Out-Null
  }
  if ($found) { Ok ('Linked: ' + (($found | ForEach-Object Name) -join ', ')) } else { Ok 'No existing skills found (nothing to link)' }
}

# ---------------------------------------------------------------- 4. VS Code profile
if (-not $NoVSCode) {
  Step "VS Code profile '$ProfileName'"
  $codeCmd = (Get-Command code -ErrorAction SilentlyContinue).Source
  if (-not $codeCmd) { throw "VS Code's 'code' command was not found. Install VS Code (with 'Add to PATH') or use -NoVSCode." }
  $codeExe = Join-Path (Split-Path (Split-Path $codeCmd)) 'Code.exe'
  if (-not (Test-Path $codeExe)) { throw "Code.exe not found next to $codeCmd" }

  $storage = Join-Path $env:APPDATA 'Code\User\globalStorage\storage.json'
  function Get-ProfileLocation {
    if (-not (Test-Path $storage)) { return $null }
    $p = (Get-Content $storage -Raw | ConvertFrom-Json).userDataProfiles | Where-Object { $_.name -eq $ProfileName } | Select-Object -First 1
    if ($p) { return $p.location } else { return $null }
  }
  $loc = Get-ProfileLocation
  if (-not $loc) {
    Write-Host "   Creating the profile: a VS Code window will open (you can close it afterwards)."
    & $codeCmd --profile $ProfileName --new-window | Out-Null
    for ($i = 0; $i -lt 60 -and -not $loc; $i++) { Start-Sleep 1; $loc = Get-ProfileLocation }
    if (-not $loc) { throw "VS Code did not create the profile '$ProfileName'. Create it manually (gear > Profiles > New Profile) and re-run." }
  }
  Ok "Profile folder id: $loc"

  # Pick the extension version to pin
  if (-not $ExtensionVersion) {
    $have = & $codeCmd --list-extensions --show-versions 2>$null | Where-Object { $_ -like 'anthropic.claude-code@*' } | Select-Object -First 1
    if ($have) { $ExtensionVersion = ($have -split '@')[1] }
  }
  if (-not $ExtensionVersion) {
    try {
      $q = @{ filters = @(@{ criteria = @(@{ filterType = 7; value = 'anthropic.claude-code' }) }); flags = 0x1 } | ConvertTo-Json -Depth 6
      $res = Invoke-RestMethod 'https://marketplace.visualstudio.com/_apis/public/gallery/extensionquery' -Method Post -Body $q `
        -ContentType 'application/json' -Headers @{ Accept = 'application/json;api-version=3.0-preview.1' }
      $ExtensionVersion = $res.results[0].extensions[0].versions[0].version
    } catch { Warn 'Could not look up the latest extension version; installing unpinned.' }
  }
  $ext = 'anthropic.claude-code'; if ($ExtensionVersion) { $ext = "$ext@$ExtensionVersion" }
  & $codeCmd --profile $ProfileName --install-extension $ext --force 2>$null | Out-Null
  $installed = & $codeCmd --profile $ProfileName --list-extensions --show-versions 2>$null | Where-Object { $_ -like 'anthropic.claude-code@*' }
  if (-not $installed) { throw 'Claude Code extension did not install into the profile.' }
  Ok "Installed $installed (pinned: no auto-updates in this profile)"

  # Profile settings: point Claude Code at our config folder
  $profDir = Join-Path $env:APPDATA "Code\User\profiles\$loc"
  New-Item -ItemType Directory -Force $profDir | Out-Null
  $ps = Join-Path $profDir 'settings.json'
  $cur = $null
  if (Test-Path $ps) {
    try { $cur = Get-Content $ps -Raw | ConvertFrom-Json } catch { Copy-Item $ps "$ps.bak" -Force; Warn "Profile settings had comments/invalid JSON; backed up to settings.json.bak and replaced" }
  }
  if (-not $cur) { $cur = New-Object PSObject }
  $vars = @(@{ name = 'CLAUDE_CONFIG_DIR'; value = $ConfigDir }, @{ name = 'DISABLE_AUTOUPDATER'; value = '1' })
  $cur | Add-Member -NotePropertyName 'claudeCode.environmentVariables' -NotePropertyValue $vars -Force
  $cur | Add-Member -NotePropertyName 'claudeCode.disableLoginPrompt' -NotePropertyValue $true -Force
  $cur | Add-Member -NotePropertyName 'workbench.startupEditor' -NotePropertyValue 'none' -Force
  $cur | Add-Member -NotePropertyName 'window.title' -NotePropertyValue ("[$ProfileName] " + '${activeEditorShort}${separator}${rootName}') -Force
  Write-Utf8 $ps ($cur | ConvertTo-Json -Depth 6)
  Ok 'Profile settings written'

  # Launcher
  $vbs = (Get-Content (Join-Path $repo 'src\openclaude.vbs') -Raw).Replace('__CODE_EXE__', $codeExe).Replace('__PROFILE__', $ProfileName)
  Write-Utf8 (Join-Path $ConfigDir 'openclaude.vbs') $vbs

  # ---------------------------------------------------------------- 5. Right-click menu
  if (-not $NoContextMenu) {
    Step 'Right-click menu: "Open with OpenClaude"'
    $vbsPath = Join-Path $ConfigDir 'openclaude.vbs'
    foreach ($e in @(@{ k = 'Directory\shell\OpenClaude'; a = '%1' }, @{ k = 'Directory\Background\shell\OpenClaude'; a = '%V' }, @{ k = 'Drive\shell\OpenClaude'; a = '%1' })) {
      $base = "HKCU:\Software\Classes\$($e.k)"
      New-Item -Path "$base\command" -Force | Out-Null
      Set-ItemProperty $base -Name '(default)' -Value 'Open with OpenClaude'
      Set-ItemProperty $base -Name 'Icon' -Value "`"$codeExe`""
      Set-ItemProperty "$base\command" -Name '(default)' -Value "wscript.exe `"$vbsPath`" `"$($e.a)`""
    }
    Ok 'Added (Windows 11: under "Show more options" / Shift+F10)'
  }
}

# ---------------------------------------------------------------- 6. Test
if (-not $SkipTest) {
  Step 'Testing the model (uses 1 free request)'
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ConfigDir 'fix-models.ps1')
}

Write-Host "`nDone." -ForegroundColor Green
if (-not $NoVSCode) { Write-Host '  Use it: right-click a folder > Open with OpenClaude (or switch VS Code to the profile and open Claude Code).' }
Write-Host "  Terminal: `"$(Join-Path $ConfigDir 'claude-or.cmd')`" (needs the Claude Code CLI: npm i -g @anthropic-ai/claude-code)"
Write-Host "  Broken model? Double-click `"$(Join-Path $ConfigDir 'Fix OpenClaude.cmd')`""
