<#
.SYNOPSIS
    Универсальный шаблон скрипта обнаружения (Detection Method) для SCCM (ConfigMgr).
.DESCRIPTION
    Проверяет наличие установленного ПО в ветках Uninstall реестра (x64 и WOW6432Node)
    по DisplayName и сравнивает DisplayVersion с минимально требуемой версией.
    Для корректной работы в ConfigMgr скрипт выводит строку в STDOUT только при успешном обнаружении.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

# --- Параметры проверки (заменить под конкретное ПО) ---
$TargetDisplayName = 'Application Name*'
$MinVersion        = [version]'1.0.0.0'
# -------------------------------------------------------

$UninstallPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
)

$DetectedApp = Get-ItemProperty -Path $UninstallPaths | Where-Object {
    $_.DisplayName -like $TargetDisplayName -and
    $_.DisplayVersion -and
    ([version]($_.DisplayVersion -replace '[^0-9\.]', '') -ge $MinVersion)
} | Select-Object -First 1

if ($DetectedApp) {
    Write-Output "Detected: $($DetectedApp.DisplayName) ($($DetectedApp.DisplayVersion))"
    exit 0
}
else {
    # Пустой вывод означает для ConfigMgr, что приложение не установлено
    exit 0
}
