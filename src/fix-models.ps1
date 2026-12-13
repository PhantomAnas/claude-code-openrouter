<#
  fix-models.ps1: find a working FREE OpenRouter model for Claude Code and switch to it.

  Usage (PowerShell):
    .\fix-models.ps1               # test the current model; if it fails, find & switch to a working free model
    .\fix-models.ps1 -List         # only list free models that support tools (uses no quota)
    .\fix-models.ps1 -Use "<id>"   # switch to a specific model id, e.g. "google/gemma-4-31b-it:free"
    .\fix-models.ps1 -Quota        # show today's free request usage

  Each model test uses 1 of the 50 free daily requests; at most 4 are tested.
#>
param([switch]$List, [string]$Use, [switch]$Quota)
$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot
$settingsPath = Join-Path $dir 'settings.json'
$key = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir 'get-key.ps1')
if (-not $key) { Write-Host 'No key found in .env' -ForegroundColor Red; exit 1 }
$hdr = @{ Authorization = "Bearer $key" }

function Show-Quota {
  $d = (Invoke-RestMethod 'https://openrouter.ai/api/v1/key' -Headers $hdr).data
  Write-Host ("Free requests today: {0}/{1} used" -f $d.free_model_daily_requests.used, $d.free_model_daily_requests.limit)
}

function Test-Model([string]$id) {
  $body = @{ model = $id; max_tokens = 300
    messages = @(@{ role = 'user'; content = 'List the files in the current folder. Use the tool.' })
    tools = @(@{ name = 'list_dir'; description = 'List files'; input_schema = @{ type = 'object'; properties = @{ path = @{ type = 'string' } }; required = @('path') } })
  } | ConvertTo-Json -Depth 10
  try {
    $r = Invoke-RestMethod 'https://openrouter.ai/api/v1/messages' -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 90 `
         -Headers @{ Authorization = "Bearer $key"; 'anthropic-version' = '2023-06-01' }
    return [bool]($r.content | Where-Object { $_.type -eq 'tool_use' })
  } catch {
    Write-Host "   error: $($_.Exception.Message)" -ForegroundColor DarkYellow
    return $false
  }
}

function Set-Model([string]$id) {
  $s = Get-Content $settingsPath -Raw | ConvertFrom-Json
  foreach ($n in 'ANTHROPIC_MODEL','ANTHROPIC_DEFAULT_OPUS_MODEL','ANTHROPIC_DEFAULT_SONNET_MODEL','ANTHROPIC_DEFAULT_HAIKU_MODEL','CLAUDE_CODE_SUBAGENT_MODEL') {
    $s.env | Add-Member -NotePropertyName $n -NotePropertyValue $id -Force
  }
  Copy-Item $settingsPath "$settingsPath.bak" -Force
  [IO.File]::WriteAllText($settingsPath, ($s | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
  Write-Host "Switched all roles to: $id  (old settings saved as settings.json.bak)" -ForegroundColor Green
  Write-Host 'Restart Claude Code (close the VS Code window and reopen with OpenClaude) to use it.'
}

if ($Quota) { Show-Quota; exit }

$models = (Invoke-RestMethod 'https://openrouter.ai/api/v1/models').data |
  Where-Object { $_.id -like '*:free' -and $_.supported_parameters -contains 'tools' } |
  Sort-Object { -[int64]$_.context_length }

if ($List) {
  Write-Host 'Free models that support tools:'
  $models | ForEach-Object { '  {0}  (context {1})' -f $_.id, $_.context_length }
  exit
}

if ($Use) { Set-Model $Use; exit }

$current = (Get-Content $settingsPath -Raw | ConvertFrom-Json).env.ANTHROPIC_MODEL
Write-Host "Current model: $current"
if ($models.id -contains $current) {
  Write-Host 'Testing current model...'
  if (Test-Model $current) { Write-Host 'Current model works. Nothing to fix.' -ForegroundColor Green; Show-Quota; exit }
} else { Write-Host 'Current model is no longer offered for free.' -ForegroundColor Yellow }

# Prefer big, known-good families first, then everything else by context size. Skip tiny models.
$pref = 'nemotron-3-ultra','nemotron-3.5-super','gemma-4-31b','qwen','deepseek','glm','kimi','gpt-oss','muse','gemma'
$cands = $models | Where-Object { $_.id -ne $current -and $_.id -notmatch '1\.7b|nano|lightning|toolcall' } |
  Sort-Object { $i = 0; foreach ($p in $pref) { if ($_.id -match [regex]::Escape($p)) { return $i }; $i++ }; 99 }
$tested = 0
foreach ($m in $cands) {
  if ($tested -ge 4) { break }
  $tested++
  Write-Host "Testing $($m.id) ..."
  if (Test-Model $m.id) { Set-Model $m.id; Show-Quota; exit }
}
Write-Host 'No working free model found in this run. Try again later, or run with -List and pick one with -Use.' -ForegroundColor Red
Show-Quota
