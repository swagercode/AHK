#Requires AutoHotkey v2.0
#SingleInstance Force

; Win+key activates manually assigned windows, except Win+B for tray focus and Win+X for the power-user menu.
; Win+Shift+A assigns the active window to the next empty slot.
; Win+Ctrl+key assigns the active window to that exact key.
; Win+Shift+C clears all slots.

settingsFile := A_AppData "\ManualWindowSlots.ini"
slots := Map()
slotKeys := BuildSlotKeys()
LoadSlots()

for key in slotKeys {
    Hotkey "#" key, ActivateSlot.Bind(key)
    Hotkey "#^" key, AssignExactSlot.Bind(key)
}

#+a::AssignNextSlot()
#+c::ClearAllSlots()

#HotIf IsTerminalWindow()
^j::ScrollTerminal("down")
^k::ScrollTerminal("up")
#HotIf

IsTerminalWindow() {
    processName := WinGetProcessName("A")
    return processName = "WindowsTerminal.exe"
        || processName = "OpenConsole.exe"
        || processName = "conhost.exe"
}

ScrollTerminal(direction, *) {
    processName := WinGetProcessName("A")

    if processName = "WindowsTerminal.exe" {
        if direction = "down" {
            Send "^+{Down}"
        } else {
            Send "^+{Up}"
        }
        return
    }

    if direction = "down" {
        Send "{WheelDown 3}"
    } else {
        Send "{WheelUp 3}"
    }
}

ActivateSlot(key, *) {
    global slots

    if !slots.Has(key) {
        ShowTip("Win+" FormatKeyName(key) " is empty.")
        return
    }

    slot := slots[key]
    hwnd := slot.hwnd
    if hwnd && WinExist("ahk_id " hwnd) {
        WinActivate "ahk_id " hwnd
        return
    }

    hwnd := FindSlotWindow(slot)
    if hwnd {
        slot.hwnd := hwnd
        slot.pid := WinGetPID("ahk_id " hwnd)
        slots[key] := slot
        SaveSlot(key, slot)
        WinActivate "ahk_id " hwnd
    } else {
        ShowTip("Win+" FormatKeyName(key) " window is not open.")
    }
}

AssignNextSlot(*) {
    global slots, slotKeys

    for key in slotKeys {
        if !slots.Has(key) {
            AssignSlot(key)
            return
        }
    }

    ShowTip("All slots are full. Use Win+Shift+C to clear them.")
}

AssignExactSlot(key, *) {
    AssignSlot(key)
}

AssignSlot(key) {
    global slots, settingsFile

    hwnd := WinExist("A")
    if !hwnd {
        ShowTip("No active window to assign.")
        return
    }

    title := WinGetTitle("ahk_id " hwnd)
    processName := WinGetProcessName("ahk_id " hwnd)
    if !title {
        title := "Untitled window"
    }

    pid := WinGetPID("ahk_id " hwnd)

    slots[key] := { hwnd: hwnd, pid: pid, title: title, processName: processName }
    SaveSlot(key, slots[key])
    ShowTip("Assigned Win+" FormatKeyName(key) ": " title " [" pid "]")
}

SaveSlot(key, slot) {
    global settingsFile

    section := "Slot_" key
    IniWrite slot.hwnd, settingsFile, section, "hwnd"
    IniWrite slot.pid, settingsFile, section, "pid"
    IniWrite slot.title, settingsFile, section, "title"
    IniWrite slot.processName, settingsFile, section, "process"
}

ClearAllSlots(*) {
    global slots, settingsFile

    slots.Clear()
    if FileExist(settingsFile) {
        FileDelete settingsFile
    }
    ShowTip("Cleared all window slots.")
}

LoadSlots() {
    global slots, settingsFile, slotKeys

    for key in slotKeys {
        section := "Slot_" key
        hwnd := Integer(IniRead(settingsFile, section, "hwnd", "0"))
        pid := Integer(IniRead(settingsFile, section, "pid", "0"))
        title := IniRead(settingsFile, section, "title", "")
        processName := IniRead(settingsFile, section, "process", "")

        ; Read the old Win+1..9 storage format so existing assignments keep working.
        if !(hwnd || pid || title || processName) && IsInteger(key) {
            hwnd := Integer(IniRead(settingsFile, "Slots", key "_hwnd", "0"))
            pid := Integer(IniRead(settingsFile, "Slots", key "_pid", "0"))
            title := IniRead(settingsFile, "Slots", key "_title", "")
            processName := IniRead(settingsFile, "Slots", key "_process", "")
        }

        if hwnd || pid || title || processName {
            slots[key] := { hwnd: hwnd, pid: pid, title: title, processName: processName }
        }
    }
}

FindSlotWindow(slot) {
    if slot.hwnd && WinExist("ahk_id " slot.hwnd) {
        return slot.hwnd
    }

    if slot.pid {
        matches := []
        for hwnd in WinGetList("ahk_pid " slot.pid) {
            matches.Push(hwnd)
        }
        if matches.Length = 1 {
            return matches[1]
        }
    }

    titleMatches := []
    for hwnd in WinGetList() {
        title := WinGetTitle("ahk_id " hwnd)
        processName := WinGetProcessName("ahk_id " hwnd)
        if title = slot.title && processName = slot.processName {
            titleMatches.Push(hwnd)
        }
    }

    if titleMatches.Length = 1 {
        return titleMatches[1]
    }

    return 0
}

ShowTip(message) {
    ToolTip message
    SetTimer () => ToolTip(), -1200
}

BuildSlotKeys() {
    keys := []

    Loop 9 {
        keys.Push(String(A_Index))
    }
    keys.Push("0")

    Loop 26 {
        key := Chr(96 + A_Index)
        if !HasReservedWinKey(key) {
            keys.Push(key)
        }
    }

    Loop 24 {
        keys.Push("F" A_Index)
    }

    for key in ["Tab", "Enter", "Backspace", "Esc", "Delete", "Insert", "Home", "End", "PgUp", "PgDn", "Up", "Down", "Left", "Right"] {
        keys.Push(key)
    }

    Loop 10 {
        keys.Push("Numpad" (A_Index - 1))
    }

    for key in ["NumpadDiv", "NumpadMult", "NumpadAdd", "NumpadSub", "NumpadDot"] {
        keys.Push(key)
    }

    return keys
}

HasReservedWinKey(key) {
    return key = "b" || key = "x"
}

FormatKeyName(key) {
    if RegExMatch(key, "i)^f\d+$") {
        return StrUpper(key)
    }

    return StrUpper(key)
}
