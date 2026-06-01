#Requires AutoHotkey v2.0
#SingleInstance Force

scriptsDir := "C:\Users\Luke\Documents\AHK"

Loop Files scriptsDir "\*.ahk"
{
    if A_LoopFileFullPath = A_ScriptFullPath
        continue

    Run A_LoopFileFullPath, scriptsDir
}
