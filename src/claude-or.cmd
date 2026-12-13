@echo off
rem Claude Code CLI using OpenRouter (config + key in this folder). Normal `claude` is unaffected.
set "CLAUDE_CONFIG_DIR=%~dp0"
set "DISABLE_AUTOUPDATER=1"
claude %*
