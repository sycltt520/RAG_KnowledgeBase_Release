Set WshShell = CreateObject("WScript.Shell")
Set FSO = CreateObject("Scripting.FileSystemObject")

currentDir = WshShell.CurrentDirectory
WshShell.CurrentDirectory = FSO.GetParentFolderName(WScript.ScriptFullName)

WshShell.Run "taskkill /F /IM RAGServer.exe", 0, True
WshShell.Run "taskkill /F /IM fix_proxy.exe", 0, True
WScript.Sleep 1000

WshShell.Run "RAGServer.exe", 0, False
WScript.Sleep 5000

WshShell.Run "http://localhost:8000"

WshShell.CurrentDirectory = currentDir
