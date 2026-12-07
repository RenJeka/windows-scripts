# Встановлення windows-scripts на цей ПК.
# Запуск:  powershell -ExecutionPolicy Bypass -File install.ps1
# Повторний запуск безпечний: оновлює ярлики й перезапускає скрипти.

$ErrorActionPreference = 'Stop'
$root    = $PSScriptRoot
$ahk     = Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe'
$startup = [Environment]::GetFolderPath('Startup')
$backup  = Join-Path $env:LOCALAPPDATA 'windows-scripts\backup'

# 1. AutoHotkey v2
if (-not (Test-Path $ahk)) {
    Write-Host 'Встановлюю AutoHotkey v2 через winget...'
    winget install --id AutoHotkey.AutoHotkey -e --silent --accept-source-agreements --accept-package-agreements
    if (-not (Test-Path $ahk)) { throw "AutoHotkey v2 не знайдено: $ahk" }
}
Write-Host "AutoHotkey v2: $ahk"

# 2. Скрипти: назва ярлика в автозапуску -> файл у репозиторії
$scripts = @{
    'explorer-tabs' = 'explorer-tabs\explorer-tabs.ahk'
}
# Старі версії, які лежали прямо в автозапуску
$legacy = @('open_file_explorer.ahk', 'explorer-tabs.ahk')

# 3. Зупинити запущені копії (і старі, і нові)
$names = ($legacy + ($scripts.Values | ForEach-Object { Split-Path $_ -Leaf })) | Select-Object -Unique
Get-CimInstance Win32_Process | Where-Object {
    $cl = $_.CommandLine
    $_.Name -like 'AutoHotkey*.exe' -and $cl -and ($names | Where-Object { $cl -like "*$_*" })
} | ForEach-Object {
    Write-Host "Зупиняю: $($_.CommandLine)"
    Stop-Process -Id $_.ProcessId -Force
}

# 4. Старі файли з автозапуску — у бекап
foreach ($old in $legacy) {
    $f = Join-Path $startup $old
    if (Test-Path $f) {
        New-Item -ItemType Directory -Force $backup | Out-Null
        $dest = Join-Path $backup ('{0}.{1:yyyyMMdd-HHmmss}' -f $old, (Get-Date))
        Move-Item $f $dest
        Write-Host "Старий файл перенесено в бекап: $dest"
    }
}

# 5. Ярлики в автозапуску й запуск
$wsh = New-Object -ComObject WScript.Shell
foreach ($name in $scripts.Keys) {
    $script = Join-Path $root $scripts[$name]
    $lnk = $wsh.CreateShortcut((Join-Path $startup "$name.lnk"))
    $lnk.TargetPath = $ahk
    $lnk.Arguments = "`"$script`""
    $lnk.WorkingDirectory = Split-Path $script
    $lnk.Description = "windows-scripts: $name"
    $lnk.Save()
    Start-Process $ahk -ArgumentList "`"$script`""
    Write-Host "Встановлено й запущено: $name"
}
Write-Host 'Готово.'
