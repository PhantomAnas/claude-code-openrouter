# Prints the OpenRouter key from .env next to this script (used by Claude Code's apiKeyHelper).
$line = Get-Content (Join-Path $PSScriptRoot '.env') | Where-Object { $_ -match '^\s*OPENROUTER_API_KEY\s*=' } | Select-Object -First 1
if (-not $line) { [Console]::Error.WriteLine('OPENROUTER_API_KEY missing in .env'); exit 1 }
[Console]::Out.Write(($line -split '=', 2)[1].Trim())
