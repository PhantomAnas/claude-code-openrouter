' OpenClaude launcher: opens a folder in the VS Code profile that uses OpenRouter,
' then opens the Claude Code panel. install.ps1 fills in the two placeholders.
' Usage: wscript openclaude.vbs "<folder>"
Set sh = CreateObject("WScript.Shell")
code = "__CODE_EXE__"
profileName = "__PROFILE__"
folder = ""
If WScript.Arguments.Count > 0 Then folder = WScript.Arguments(0)
If Right(folder, 1) = "\" And Len(folder) > 3 Then folder = Left(folder, Len(folder) - 1)
sh.Run """" & code & """ --profile """ & profileName & """ --new-window """ & folder & """", 0, False
WScript.Sleep 6000
sh.Run """" & code & """ --profile """ & profileName & """ --open-url ""vscode://anthropic.claude-code/open""", 0, False
