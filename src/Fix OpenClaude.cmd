@echo off
rem Double-click: checks the OpenRouter model and switches to a working free one if needed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0fix-models.ps1"
echo.
pause
