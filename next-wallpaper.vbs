' Switch to the next wallpaper of the current mode, with no console window.
Set fso = CreateObject("Scripting.FileSystemObject")
here = fso.GetParentFolderName(WScript.ScriptFullName)
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & here & "\wallpaper-mode-sync.ps1"" -Next"
CreateObject("WScript.Shell").Run cmd, 0, False
