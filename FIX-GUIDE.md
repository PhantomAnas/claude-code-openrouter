# Fix guide: Claude Code on OpenRouter ("OpenClaude")

Claude Code (the VS Code extension and CLI) runs on **free OpenRouter models** in a separate VS Code profile, so your normal Claude Code login isn't touched.
If something breaks, try **Quick fix** first. If that doesn't help, paste this whole file into ChatGPT or Claude together with the error message and ask for help.

> Paths below use the default install folder `%USERPROFILE%\.claude-openrouter`. If you installed with `-ConfigDir`, use that folder instead.

---

## Quick fix (try this first)
Double-click **`%USERPROFILE%\.claude-openrouter\Fix OpenClaude.cmd`**.
- It tests the current model. If the model is broken or gone, it finds a working free model and switches to it. Each model tested uses 1 free request, and it tests at most 4.
- Then **close the VS Code window and reopen the folder with "Open with OpenClaude"**.

---

## How the setup works (for the AI helping me)

| Thing | Where / what |
|---|---|
| Config folder | `%USERPROFILE%\.claude-openrouter\` (Claude Code uses it because `CLAUDE_CONFIG_DIR` points there) |
| Settings (models, URL) | `<config>\settings.json` |
| API key | `<config>\.env`, line `OPENROUTER_API_KEY=sk-or-v1-...`. **Not** in Windows environment variables |
| Key reader | `<config>\get-key.ps1`. `settings.json` uses it through `"apiKeyHelper"` |
| Model fixer | `<config>\fix-models.ps1` (plus the `Fix OpenClaude.cmd` double-click wrapper) |
| Right-click menu | Registry `HKCU\Software\Classes\Directory\shell\OpenClaude` (also `Directory\Background\shell\OpenClaude` and `Drive\shell\OpenClaude`), which runs `wscript.exe <config>\openclaude.vbs "<folder>"` |
| Launcher | `<config>\openclaude.vbs`: runs `Code.exe --profile OpenRouter --new-window <folder>`, then opens the Claude panel through `vscode://anthropic.claude-code/open` |
| VS Code profile | Named **OpenRouter**. Its folder id is in `%APPDATA%\Code\User\globalStorage\storage.json` → `userDataProfiles`. Its settings are in `%APPDATA%\Code\User\profiles\<id>\settings.json`, with `claudeCode.environmentVariables` = `CLAUDE_CONFIG_DIR` |
| Extension | Claude Code, version-pinned in the OpenRouter profile only (no auto-update) |
| Terminal version | `<config>\claude-or.cmd` (needs the Claude Code CLI) |
| Memory and history | `<config>\projects` is a junction to `%USERPROFILE%\.claude\projects` (shared with normal Claude Code) |
| Skills | `<config>\skills\<name>` are junctions to the user's skills in `%USERPROFILE%\.claude\skills\` |
| Free limit | 50 free-model requests a day (1,000 a day once $10 of credit has been bought). Every agent step is 1 request |

`settings.json` looks like this (the model ids are what changes):
```json
{
  "apiKeyHelper": "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:/Users/<you>/.claude-openrouter/get-key.ps1\"",
  "env": {
    "ANTHROPIC_BASE_URL": "https://openrouter.ai/api",
    "ANTHROPIC_MODEL": "nvidia/nemotron-3-ultra-550b-a55b:free",
    "ANTHROPIC_DEFAULT_OPUS_MODEL": "nvidia/nemotron-3-ultra-550b-a55b:free",
    "ANTHROPIC_DEFAULT_SONNET_MODEL": "nvidia/nemotron-3-ultra-550b-a55b:free",
    "ANTHROPIC_DEFAULT_HAIKU_MODEL": "nvidia/nemotron-3.5-super-vl:free",
    "CLAUDE_CODE_SUBAGENT_MODEL": "nvidia/nemotron-3-ultra-550b-a55b:free",
    "DISABLE_AUTOUPDATER": "1",
    "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"
  }
}
```
Important: `ANTHROPIC_BASE_URL` must be `https://openrouter.ai/api`, **not** `.../api/v1`, because Claude Code adds `/v1/messages` itself.

---

## Useful commands (PowerShell)
```powershell
cd $env:USERPROFILE\.claude-openrouter

.\fix-models.ps1 -Quota                     # how many free requests are used today
.\fix-models.ps1 -List                      # free models that support tools (uses no quota)
.\fix-models.ps1                            # test current model; auto-switch if broken
.\fix-models.ps1 -Use "google/gemma-4-31b-it:free"   # switch to a specific model

.\claude-or.cmd -p "say hi"                 # quick test of Claude Code through OpenRouter (uses ~1-2 requests)
```
If PowerShell blocks scripts, use `powershell -ExecutionPolicy Bypass -File .\fix-models.ps1 -List`.

To undo the last model switch: `Move-Item settings.json.bak settings.json -Force`

To repair everything (keeps your key), re-run the installer from the repo folder: `powershell -ExecutionPolicy Bypass -File .\install.ps1`

---

## Common errors

| Error / symptom | Cause | Fix |
|---|---|---|
| `model not found`, `No endpoints found`, 404 about the model | The free model was removed or renamed | Run **Fix OpenClaude.cmd**, then reopen VS Code |
| `429`, `rate limit`, `free-models-per-day` | Used all 50 free requests today, or the model is busy | Wait until tomorrow, or switch model with `-Use`. Check with `-Quota` |
| `401`, `invalid API key`, `User not found` | Key wrong, expired or deleted | Make a new key at https://openrouter.ai/keys and put it in `.env` (`OPENROUTER_API_KEY=...`, no quotes, no spaces) |
| `402`, `insufficient credits` | Using a paid model (id without `:free`) | Switch to a `:free` model, or add credit |
| Asks me to log in or sign in to Claude | VS Code isn't in the OpenRouter profile, or the profile settings were lost | Open with right-click **Open with OpenClaude**. Check that the window title starts with `[OpenRouter]`. Re-run `install.ps1` |
| "Allow extension to open this URI?" popup | VS Code security prompt, first time only | Tick "Do not ask me again", then click Open |
| Tool calls fail, it loops, or gives weird answers | Weak or bad free model | Switch model (`-List`, then `-Use`). Bigger models work better |
| Skills missing | Skill folders moved (e.g. an account re-sync), which broke the links | Re-run `install.ps1` |
| "unrecognized_model" warning in the terminal | Harmless: Claude Code doesn't know non-Claude model names | Ignore |
| Cost shown like "$0.09" | Claude Code's own estimate, wrong for free models | Ignore. Free models cost $0 |
| Right-click entry missing on Windows 11 | Classic menu entries are under "Show more options" | Use "Show more options", or press Shift+F10 |

---

## Rules for the AI helping me
- Don't change my normal Claude Code (`%USERPROFILE%\.claude\settings.json`, or the Default VS Code profile). Only change things in the config folder above and the OpenRouter profile.
- Never delete `<config>\projects` or `<config>\skills\*` with a recursive delete. They are junctions to my real memory and skills. Remove a link with `(Get-Item <path>).Delete()`.
- Don't put the API key in Windows environment variables or in any other file. It stays in `.env` only.
- Prefer `:free` models that support tools (check with `.\fix-models.ps1 -List`).
- Keep explanations short and step by step.
