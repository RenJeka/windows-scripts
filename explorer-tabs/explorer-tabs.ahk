#Requires AutoHotkey v2.0
#SingleInstance Force
; explorer-tabs.ahk — вкладки Провідника Windows 11
;   Win+E        нова вкладка в останньому вікні Провідника (нові вікна не плодяться)
;   Win+Shift+E  усі вкладки всіх вікон — в одне вікно, без повторів, упорядковано
;   автоматично  вікно Провідника, відкрите іншою програмою (посилання file:///,
;                «Показати в папці»), стає вкладкою в останньому вікні Провідника

; ===== Налаштування =====
; Папки, що стають найлівіше (у цьому порядку) разом зі своїми підпапками.
; Можна шлях або shell:-ім'я: shell:Downloads, shell:My Video, shell:Personal (Документи).
PINNED := ["shell:Downloads", "shell:My Video", "C:\projects\erp_uss"]

; Перетворювати нові вікна Провідника від інших програм на вкладки.
; Не чіпає: Ctrl+N і «Відкрити в новому вікні» з самого Провідника, вкладку, витягнуту мишею.
ADOPT_NEW_WINDOWS := true

; Підказка з глибиною папки при наведенні миші на вкладку. Варіанти вигляду — у README.md.
DEPTH_HINT   := true
DEPTH_MARK   := "●"      ; символ одного рівня вкладеності
DEPTH_EMPTY  := "○"      ; символ решти шкали ("" — не малювати шкалу)
DEPTH_SCALE  := 8        ; довжина шкали; глибше — додається «+»
DEPTH_SEP    := " › "    ; роздільник папок у шляху
; Що показувати: {bar} шкала, {depth} число, {crumbs} шлях через DEPTH_SEP, {path} звичайний шлях, {name} назва
DEPTH_FORMAT := "{bar}  {depth}`n{crumbs}"

; ===== Далі — код =====
CoordMode("Mouse", "Screen"), CoordMode("ToolTip", "Screen")
HOME_ID := "::{F874310E-B6B7-47DC-BC84-B9E6B38F5903}"   ; «Головна»
PINNED_PATHS := ResolvePinned(PINNED)
SUPPRESS := false                  ; true — скрипт сам відкриває вікно, не перехоплювати
DEBUG_LOG := ""                    ; шлях до журналу діагностики ("" — вимкнено)
lastActive := WinExist("A"), prevActive := 0

if ADOPT_NEW_WINDOWS {
    DllCall("RegisterShellHookWindow", "Ptr", A_ScriptHwnd)
    OnMessage(DllCall("RegisterWindowMessage", "Str", "SHELLHOOK"), ShellEvent)
}
if DEPTH_HINT
    SetTimer(DepthHintTick, 200)

#e:: {
    if (hwnd := WinExist("ahk_class CabinetWClass")) {
        WinActivate(hwnd)
        if WinWaitActive(hwnd, , 2) {   ; без цього Ctrl+T міг влетіти в інше вікно
            Send("^t")
            return
        }
    }
    RunOwnWindow()
}

RunOwnWindow() {
    global SUPPRESS := true
    Run("explorer.exe")
    SetTimer(() => (SUPPRESS := false), -3000)
}

; ----- Перехоплення нових вікон -----
ShellEvent(wParam, lParam, *) {
    global lastActive, prevActive
    ev := wParam & 0x7FFF
    if (ev = 4) {                 ; HSHELL_WINDOWACTIVATED / RUDEAPPACTIVATED
        if (lParam != lastActive)
            prevActive := lastActive, lastActive := lParam
    } else if (ev = 1) {          ; HSHELL_WINDOWCREATED
        Dbg("created " lParam)
        OnNewWindow(lParam)
    }
}

OnNewWindow(h) {
    cls := ""
    try cls := WinGetClass(h)
    if (cls != "CabinetWClass")
        return
    src := (lastActive = h) ? prevActive : lastActive
    srcCls := ""
    try srcCls := WinGetClass(src)
    Dbg("new window " h ", suppress=" SUPPRESS ", from " srcCls)
    if SUPPRESS
        return
    if GetKeyState("LButton", "P")          ; вкладку витягли мишею в окреме вікно
        return Dbg("  skip: mouse button down")
    if (srcCls = "CabinetWClass")           ; нове вікно просили з самого Провідника
        return Dbg("  skip: opened from Explorer")
    target := 0
    for x in WinGetList("ahk_class CabinetWClass")
        if (x != h) {
            target := x
            break
        }
    Dbg("  target " target)
    if !target
        return
    try WinSetTransparent(0, h)             ; щоб нове вікно не мигало
    SetTimer(AdoptWindow.Bind(h, target), -1)
}

AdoptWindow(h, target) {
    ; чекаємо, поки нове вікно знатиме свою папку
    w := 0, p := "", t0 := A_TickCount
    while (A_TickCount - t0 < 4000) {
        tabs := TabsOf(h)
        if (tabs.Length = 1) {
            w := tabs[1]
            try p := w.Document.Folder.Self.Path
            if (p != "")
                break
        }
        Sleep 50
    }
    Dbg("  adopt " h ": tabs=" TabsOf(h).Length ", path=" p)
    if (p = "" || IsControlPanel(p))
        return Unhide(h)
    Sleep 200                               ; «Показати в папці» виділяє файл трохи пізніше
    sel := []
    try for it in w.Document.SelectedItems() {
        SplitPath(it.Path, &fname)
        sel.Push(fname)
    }
    WinActivate(target)
    if !WinWaitActive(target, , 2)
        return Unhide(h)
    loop 3 {                                ; вікно, що ще домальовується, може пропустити команду
        CloseWindow(h)
        t0 := A_TickCount
        while (WinExist(h) && A_TickCount - t0 < 1500)
            Sleep 50
        if !WinExist(h)
            break
    }
    if WinExist(h) {
        Dbg("  could not close " h)
        Unhide(h)
        return
    }
    if !OpenInTarget(target, NormPath(p), sel)
        TrayTip("Не вдалося відкрити вкладку: " p, "Вкладки Провідника")
}

; Журнал діагностики: задати DEBUG_LOG := "C:\шлях\explorer-tabs.log"
Dbg(s) {
    global DEBUG_LOG
    if IsSet(DEBUG_LOG) && DEBUG_LOG != ""
        FileAppend(FormatTime(, "HH:mm:ss") " " s "`n", DEBUG_LOG, "UTF-8")
}

Unhide(h) {
    try WinSetTransparent("Off", h)
}

IsControlPanel(p) => InStr(p, "::{26EE0668-A00A-44D7-9371-BEB064C98683}") = 1
    || InStr(p, "::{21EC2020-3AEA-1069-A2DD-08002B30309D}") = 1

; Папка вже відкрита у вікні — перейти на ту вкладку; ні — нова вкладка
OpenInTarget(target, p, sel) {
    k := NormKey(p)
    old := Map()                            ; вкладки, що вже є: hwnd вкладки -> COM
    for w in TabsOf(target) {
        th := TabHwnd(w)
        old[th] := w
        try if (NormKey(w.Document.Folder.Self.Path) = k) {
            loop old.Count + 8 {            ; Ctrl+Tab, доки ця вкладка не стане активною
                if (ActiveTabHwnd(target) = th)
                    break
                Send("^{Tab}")
                Sleep 120
            }
            SelectItems(w, sel)
            return true
        }
    }
    loop 3 {                                ; Ctrl+T буває, що губиться
        WinActivate(target)
        if !WinWaitActive(target, , 2)
            continue
        Send("^t")
        t0 := A_TickCount
        while (A_TickCount - t0 < 1500) {
            for w in TabsOf(target)
                if !old.Has(TabHwnd(w))     ; з'явилась нова вкладка
                    return Go(w, p) && SelectItems(w, sel)
            Sleep 50
        }
    }
    return false
}

; Власне вікно вкладки (ShellTabWindowClass) — незмінний ідентифікатор вкладки
TabHwnd(w) {
    static IID_IShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
    try {
        sb := ComObjQuery(w, IID_IShellBrowser, IID_IShellBrowser)
        ComCall(3, sb, "Ptr*", &h := 0)     ; IOleWindow::GetWindow
        return h
    }
    return 0
}
ActiveTabHwnd(win) {
    try return ControlGetHwnd("ShellTabWindowClass1", win)
    return 0
}

; ----- Підказка глибини -----
; Раз на 200 мс: якщо миша над вкладкою Провідника — підказка зі шкалою глибини
DepthHintTick() {
    static uia := 0, shown := ""
    MouseGetPos(&mx, &my, &mw)
    key := ""
    try {
        if (WinGetClass(mw) = "CabinetWClass") {
            WinGetPos(, &wy, , , mw)
            if (my - wy < 50) {                     ; смуга вкладок — вгорі вікна
                if !uia
                    uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
                name := UiaNameAt(uia, mx, my)      ; назва вкладки під мишею або ""
                if (name != "")
                    key := mw "|" name
            }
        }
    }
    static lx := 0, ly := 0
    if (key = shown && (key = "" || (mx = lx && my = ly)))
        return
    shown := key, lx := mx, ly := my
    if (key = "")
        return ToolTip(, , , 2)
    ShowHint(mw, name, mx, my)                      ; і нова вкладка, і рух миші вздовж неї
}

ShowHint(mw, name, mx, my) {
    static cache := Map()
    ck := mw "|" name
    if !cache.Has(ck) {
        cache.Clear()                               ; кешуємо лише поточну вкладку
        p := ""
        for w in TabsOf(mw)
            try if (w.LocationName = name) {
                p := w.Document.Folder.Self.Path
                break
            }
        cache[ck] := (p = "" || SubStr(p, 1, 2) = "::") ? "" : DepthText(NormPath(p), name)
    }
    if (cache[ck] != "")
        ToolTip(cache[ck], mx + 16, my + 28, 2)
}

; Назва вкладки під точкою: піднімаємось від елемента (текст, значок, ✕) до вкладки
UiaNameAt(uia, x, y) {
    static walker := 0
    el := 0, name := ""
    try {
        if !walker
            ComCall(16, uia, "Ptr*", &walker)                                   ; RawViewWalker
        ComCall(7, uia, "Int64", (y << 32) | (x & 0xFFFFFFFF), "Ptr*", &el)   ; ElementFromPoint
        loop 4 {
            ComCall(21, el, "Int*", &ct := 0)                                   ; CurrentControlType
            if (ct = 50019) {                                                   ; TabItem
                ComCall(23, el, "Ptr*", &bs := 0)                               ; CurrentName
                name := StrGet(bs, "UTF-16"), DllCall("OleAut32\SysFreeString", "Ptr", bs)
                break
            }
            parent := 0
            ComCall(3, walker, "Ptr", el, "Ptr*", &parent)                      ; GetParentElement
            ObjRelease(el), el := parent
            if !el
                break
        }
    }
    if el
        ObjRelease(el)
    return name
}

; Текст підказки за шаблоном DEPTH_FORMAT
DepthText(p, name) {
    parts := []
    if (SubStr(p, 1, 2) = "\\") {                   ; мережевий шлях: \\сервер\тека — корінь
        seg := StrSplit(SubStr(p, 3), "\")
        parts.Push("\\" seg[1] (seg.Length > 1 ? "\" seg[2] : ""))
        loop seg.Length - 2
            parts.Push(seg[A_Index + 2])
    } else
        for s in StrSplit(p, "\")
            if (s != "")
                parts.Push(s)
    depth := parts.Length - 1
    bar := ""
    loop Min(depth, DEPTH_SCALE)
        bar .= DEPTH_MARK
    if (depth > DEPTH_SCALE)
        bar .= "+"
    else if (DEPTH_EMPTY != "")
        loop DEPTH_SCALE - depth
            bar .= DEPTH_EMPTY
    crumbs := ""
    for i, s in parts
        crumbs .= (i > 1 ? DEPTH_SEP : "") s
    t := DEPTH_FORMAT
    for k, v in Map("{bar}", bar, "{depth}", depth, "{crumbs}", crumbs, "{path}", p, "{name}", name)
        t := StrReplace(t, k, v)
    return t
}

; Виділити файли за іменами (як робить «Показати в папці»)
SelectItems(w, names) {
    first := true
    for n in names {
        try {
            item := w.Document.Folder.ParseName(n)
            if item {
                w.Document.SelectItem(item, first ? 29 : 1)   ; 29 = виділити, зняти решту, показати, фокус
                first := false
            }
        }
    }
    return true
}

#+e:: MergeAll()

MergeAll() {
    wins := CollectTabs()
    if (wins.Count = 0)
        return
    MergeWindows(wins, PickTarget(wins))
}

; Map: hwnd вікна -> масив вкладок {path, name}
CollectTabs() {
    wins := Map()
    for w in ComObject("Shell.Application").Windows() {
        try {
            h := w.HWND
            if (WinGetClass(h) != "CabinetWClass")
                continue
            if !wins.Has(h)
                wins[h] := []
            wins[h].Push({path: w.Document.Folder.Self.Path, name: w.LocationName, th: TabHwnd(w)})
        }
    }
    return wins
}

; Активне вікно Провідника; якщо такого нема — те, де найбільше вкладок
PickTarget(wins) {
    a := WinActive("ahk_class CabinetWClass")
    if (a && wins.Has(a))
        return a
    target := 0, best := 0
    for h in WinGetList("ahk_class CabinetWClass")   ; згори вниз: при рівності — найсвіжіше
        if (wins.Has(h) && wins[h].Length > best)
            target := h, best := wins[h].Length
    if !target
        for h in wins
            return h
    return target
}

MergeWindows(wins, target) {
    ToolTip("Збираю вкладки…")
    all := []
    for h, tabs in wins
        for t in tabs
            all.Push(t.path)
    paths := Arrange(all)
    focus := NormKey(ActiveTabPath(target, wins[target]))

    mm := WinGetMinMax(target)
    WinGetPos(&x, &y, &w, &h, target)

    ; будуємо нове вікно; старі закриваємо лише коли все вдалося
    nh := OpenWindow()
    if !nh
        return Fail("Не відкрилось нове вікно Провідника")
    if (mm = 1)
        WinMaximize(nh)
    else if (mm = 0)
        WinMove(x, y, w, h, nh)
    if !Go(TabsOf(nh)[1], paths[1])
        return Fail("Не відкрилась папка: " paths[1])
    done := Map(NormKey(paths[1]), 1)
    loop paths.Length - 1 {
        p := paths[A_Index + 1]
        if !AddTab(nh, p, done)
            return Fail("Не відкрилась вкладка: " p)
        done[NormKey(p)] := 1
    }

    ; повертаємось на вкладку, що була активною (зараз активна остання)
    idx := paths.Length
    for i, p in paths
        if (NormKey(p) = focus)
            idx := i
    WinActivate(nh)
    if (idx < paths.Length && WinWaitActive(nh, , 2))
        loop idx                 ; перший Ctrl+Tab переносить з останньої на першу
            Send("^{Tab}")

    for h in wins
        if (h != nh)
            CloseWindow(h)
    t0 := A_TickCount
    for h in wins
        while (WinExist(h) && A_TickCount - t0 < 5000)
            Sleep 50
    left := 0
    for h in wins
        left += WinExist(h) ? 1 : 0
    ToolTip()
    if left
        TrayTip("Не закрилось старих вікон: " left, "Вкладки Провідника")
}

; Прибрати повтори й «Головну», упорядкувати
Arrange(all) {
    seen := Map(), items := []
    for p in all {
        p := NormPath(p)
        if (p = "" || p = HOME_ID || !RegExMatch(p, "^([A-Za-z]:\\|\\\\|::\{)"))
            continue   ; «Головна» і результати пошуку не переносимо
        k := NormKey(p)
        if seen.Has(k)
            continue
        seen[k] := 1
        items.Push({path: p, key: SortKey(p)})
    }
    if (items.Length = 0)
        items.Push({path: HOME_ID, key: ""})
    ; сортування вставками (вкладок небагато)
    loop items.Length - 1 {
        i := A_Index + 1, cur := items[i], j := i - 1
        while (j >= 1 && StrCompare(items[j].key, cur.key, true) > 0)
            items[j + 1] := items[j], j--
        items[j + 1] := cur
    }
    out := []
    for it in items
        out.Push(it.path)
    return out
}

; Ключ: спершу група (закріплені папки по порядку, потім решта, потім системні),
; далі порядок дерева: батьківська папка перед дочірньою, глибші — правіше
SortKey(p) {
    k := StrLower(p)
    rank := PINNED_PATHS.Length + (SubStr(p, 1, 2) = "::" ? 2 : 1)
    for i, pin in PINNED_PATHS {
        pk := StrLower(pin)
        if (k = pk || InStr(k, RTrim(pk, "\") "\") = 1) {
            rank := i
            break
        }
    }
    return Format("{:02}", rank) "|" StrReplace(k, "\", Chr(1))
}

; Активна вкладка вікна: за її власним вікном, запасний шлях — за заголовком
ActiveTabPath(h, tabs) {
    a := ActiveTabHwnd(h)
    for t in tabs
        if (a && t.th = a)
            return t.path
    title := WinGetTitle(h), best := "", bestLen := 0
    for t in tabs
        if (t.name != "" && InStr(title, t.name) = 1 && StrLen(t.name) > bestLen)
            best := t.path, bestLen := StrLen(t.name)
    return best
}

; COM-об'єкти вкладок вікна в порядку створення
TabsOf(h) {
    out := []
    for w in ComObject("Shell.Application").Windows()
        try if (w.HWND = h)
            out.Push(w)
    return out
}

OpenWindow() {
    before := Map()
    for h in WinGetList("ahk_class CabinetWClass")
        before[h] := 1
    Run("explorer.exe")
    t0 := A_TickCount
    while (A_TickCount - t0 < 8000) {
        for h in WinGetList("ahk_class CabinetWClass")
            if (!before.Has(h) && TabsOf(h).Length) {
                Sleep 300          ; даємо вікну домалюватись
                return h
            }
        Sleep 100
    }
    return 0
}

; Нова вкладка = та, чия папка ще не серед уже відкритих (done)
AddTab(nh, p, done) {
    loop 3 {                      ; щойно відкрите вікно іноді пропускає Ctrl+T
        WinActivate(nh)
        if !WinWaitActive(nh, , 2)
            continue
        Send("^t")
        t0 := A_TickCount
        while (A_TickCount - t0 < 1500) {
            for w in TabsOf(nh)
                try if !done.Has(NormKey(w.Document.Folder.Self.Path))
                    return Go(w, p)
            Sleep 50
        }
    }
    return false
}

; Закрити вікно з усіма вкладками, як кнопкою ✕ (WinClose закриває лише активну вкладку)
CloseWindow(h) => PostMessage(0x112, 0xF060, 0, , h)   ; WM_SYSCOMMAND, SC_CLOSE

; Перейти вкладкою в папку і дочекатися, поки перейде
Go(w, p) {
    try w.Navigate2(SubStr(p, 1, 2) = "::" ? "shell:" p : p)   ; «::{…}» без shell: зависає
    catch
        return false
    k := NormKey(p), t0 := A_TickCount
    while (A_TickCount - t0 < 3000) {
        try if (NormKey(w.Document.Folder.Self.Path) = k)
            return true
        Sleep 50
    }
    return true   ; підтвердження не дочекались — не критично
}

Fail(msg) {
    ToolTip()
    TrayTip(msg "`nСтарі вікна не чіпав.", "Вкладки Провідника")
}

NormPath(p) {
    if RegExMatch(p, "^[A-Za-z]:\\?$")
        return SubStr(p, 1, 2) "\"
    return RTrim(p, "\")
}
NormKey(p) => StrLower(NormPath(p))

ResolvePinned(list) {
    out := []
    for p in list {
        if (InStr(p, "shell:") = 1) {
            try p := ComObject("Shell.Application").NameSpace(p).Self.Path
            catch
                continue
        }
        out.Push(NormPath(p))
    }
    return out
}
