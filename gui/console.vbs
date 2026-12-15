' Launches the AuraWall console GUI without a console window.
Set fso = CreateObject("Scripting.FileSystemObject")
scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & scriptDir & "\wallpaper-console.ps1"""
CreateObject("WScript.Shell").Run cmd, 0, False
