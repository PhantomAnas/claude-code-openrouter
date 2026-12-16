# Claude Code on OpenRouter (free models), for Windows

> ⚠️ **Known issue (fix planned):** VS Code remembers which profile a folder was opened in. After you use **Open with OpenClaude** on a folder, opening that same folder the normal way ("Open with Code", `code .`) can bring it up in the **OpenRouter** profile again, so Claude Code runs on OpenRouter instead of your normal login. New windows opened from an OpenRouter window can also inherit the profile.
> **Workaround:** open it with `code --profile Default "<folder>"`, or in VS Code pick ⚙ (Manage) → Profiles → **Default**.
> A future version will use a fully separate VS Code instance (`--user-data-dir` / `--extensions-dir`) instead of a profile, which removes this problem.

Use the **Claude Code VS Code extension** with **free OpenRouter models**, in its own VS Code profile, while your normal Claude Code (Pro/Max login) keeps working.

- 🖱️ Right-click any folder, choose **Open with OpenClaude**, and VS Code opens with Claude Code running on OpenRouter
- 🔑 The API key is kept in one `.env` file. It isn't in your environment variables or in VS Code settings
- 🧠 Shares your memory, chat history and skills with your normal Claude Code (optional)
- 📌 The extension is version-pinned in that profile, so an update can't break the setup
- 🛠️ One double-click fixes a dead model: it finds a working free model and switches to it

> Unofficial. Not affiliated with Anthropic or OpenRouter. Claude Code is Anthropic's product and is subject to its terms.
> OpenRouter documents Claude Code support, but guarantees it only with Anthropic models. Free non-Anthropic models work, but are weaker than Claude.

---

## Requirements
- Windows 10/11
- [VS Code](https://code.visualstudio.com/) with the `code` command on PATH (the installer's default)
- A free [OpenRouter](https://openrouter.ai) account and API key ([openrouter.ai/keys](https://openrouter.ai/keys))
- Optional, for terminal use: Claude Code CLI (`npm i -g @anthropic-ai/claude-code`)

## Install (2 minutes)
```powershell
git clone https://github.com/PhantomAnas/claude-code-openrouter.git
cd claude-code-openrouter
powershell -ExecutionPolicy Bypass -File .\install.ps1
```
Paste your OpenRouter key when asked (input is hidden). The installer:
1. Checks the key with OpenRouter.
2. Creates `%USERPROFILE%\.claude-openrouter\`, with the key in `.env`, `settings.json` and the helper scripts.
3. Links your memory, chat history and skills from `%USERPROFILE%\.claude` (only links; nothing is copied or moved).
4. Creates a VS Code profile **OpenRouter** (a VS Code window opens once) and installs the Claude Code extension there, pinned.
5. Adds **Open with OpenClaude** to the folder right-click menu.
6. Tests the model with 1 request.

Re-running `install.ps1` is safe. It repairs the setup and keeps your key.

## Use
- **Right-click a folder → Open with OpenClaude.** On Windows 11 it's under **Show more options** (or press Shift+F10).
- First time only: VS Code asks *"Allow Claude Code to open this URI?"*. Tick **Do not ask me again**, then click **Open**.
- Chat as usual. The window title starts with **[OpenRouter]**.
- **Normal Claude:** use VS Code's normal "Open with Code", or switch the profile back to **Default** (gear → Profiles).
- **Terminal:** `%USERPROFILE%\.claude-openrouter\claude-or.cmd`. Plain `claude` stays your normal Claude.

## Limits
- Free OpenRouter models allow **50 requests a day** (1,000 a day once you've bought $10 of credit). **Every agent step is a request**, so 50 is roughly 5–10 small tasks.
- Free models come and go. If one disappears, use the fix below.
- The "cost" Claude Code shows is its own estimate and is wrong here. Free models cost $0.

## Fix
- **Model errors:** double-click `%USERPROFILE%\.claude-openrouter\Fix OpenClaude.cmd`, then reopen the folder.
- **Anything else:** see [FIX-GUIDE.md](FIX-GUIDE.md). You can paste the whole file into ChatGPT or Claude with your error.

```powershell
cd $env:USERPROFILE\.claude-openrouter
.\fix-models.ps1 -Quota      # free requests used today
.\fix-models.ps1 -List       # free models with tool support (no quota used)
.\fix-models.ps1 -Use "<model id>"   # switch model
```

## Installer options
| Option | Default | Meaning |
|---|---|---|
| `-ApiKey` | asked | OpenRouter key |
| `-ConfigDir` | `%USERPROFILE%\.claude-openrouter` | separate Claude config folder |
| `-ProfileName` | `OpenRouter` | VS Code profile name |
| `-Model` | `nvidia/nemotron-3-ultra-550b-a55b:free` | main model |
| `-FastModel` | `nvidia/nemotron-3.5-super-vl:free` | background ("haiku") model |
| `-ExtensionVersion` | your current version, else latest | Claude Code extension version to pin |
| `-NoVSCode` | | terminal-only setup |
| `-NoContextMenu` | | no right-click entry |
| `-NoShareMemory` | | separate memory/history |
| `-NoSkills` | | don't link skills |
| `-SkipTest` | | skip the 1-request test |

## How it works
- Claude Code reads its config from `CLAUDE_CONFIG_DIR`. The VS Code profile sets that variable through `claudeCode.environmentVariables`, so only that profile uses the OpenRouter config.
- The config sends requests to `ANTHROPIC_BASE_URL=https://openrouter.ai/api`. OpenRouter speaks Claude's Messages API, so the model ids are OpenRouter ids.
- `apiKeyHelper` runs `get-key.ps1`, which reads the key from `.env`.
- The right-click entry runs `openclaude.vbs`. It opens the folder in the profile, then opens Claude Code through `vscode://anthropic.claude-code/open`.

## Uninstall
```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```
This removes the right-click entry and the config folder. Only the links are removed; your real memory and skills stay. Then delete the **OpenRouter** profile in VS Code (gear → Profiles → Delete).

## License
MIT
