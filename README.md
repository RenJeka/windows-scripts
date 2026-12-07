# windows-scripts

Невеликі скрипти, що роблять Windows 11 зручнішою.

| Скрипт | Що робить | Документація |
|---|---|---|
| explorer-tabs | Вкладки Провідника: Win+E — нова вкладка, Win+Shift+E — усі вікна в одне, посилання й «Показати в папці» відкриваються вкладками, підказка глибини папки | [explorer-tabs/README.md](explorer-tabs/README.md) |

## Встановлення на новий ПК

Потрібні Windows 11, winget (є в Windows 11 з коробки) і Git.

**1.** Відкрити PowerShell і виконати одним рядком (Git ставиться, якщо його немає; потім клон і встановлення):

```powershell
if (-not (Get-Command git -EA SilentlyContinue)) { winget install --id Git.Git -e --silent --accept-source-agreements --accept-package-agreements; $env:Path += ';C:\Program Files\Git\cmd' }; git clone https://github.com/RenJeka/windows-scripts.git C:\DOCUMENTS\PERSONAL\projects\windows-scripts; powershell -ExecutionPolicy Bypass -File C:\DOCUMENTS\PERSONAL\projects\windows-scripts\install.ps1
```

**2.** Готово. `install.ps1`:
- ставить AutoHotkey v2 через winget, якщо його немає;
- зупиняє й переносить у бекап старі версії скриптів з автозапуску (`%LOCALAPPDATA%\windows-scripts\backup`);
- кладе ярлики в автозапуск (вони ведуть на файли в репозиторії) і запускає скрипти.

## Оновлення

```powershell
git -C C:\DOCUMENTS\PERSONAL\projects\windows-scripts pull; powershell -ExecutionPolicy Bypass -File C:\DOCUMENTS\PERSONAL\projects\windows-scripts\install.ps1
```

## Промпт для Claude Code

Скопіювати в сесію Claude Code на новому ПК:

```text
Встанови мені windows-scripts з https://github.com/RenJeka/windows-scripts.git у C:\DOCUMENTS\PERSONAL\projects\windows-scripts.
Якщо немає Git — постав через winget (Git.Git). Склонуй репозиторій, прочитай README.md і install.ps1,
потім запусти install.ps1 (powershell -ExecutionPolicy Bypass -File ...).
Перевір: AutoHotkey v2 стоїть, у теці автозапуску є ярлик explorer-tabs.lnk, процес AutoHotkey64.exe
з explorer-tabs.ahk запущений. Якщо на ПК інші робочі папки — запропонуй поправити PINNED
у explorer-tabs\explorer-tabs.ahk. Відповідай українською.
```

## Як додати новий скрипт

1. Тека `<назва>\` зі скриптом і `README.md`.
2. Рядок у таблиці вище.
3. Рядок у `$scripts` в `install.ps1`, якщо скрипт має стартувати з Windows.
