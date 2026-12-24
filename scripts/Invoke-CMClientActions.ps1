<#
.SYNOPSIS
    Принудительный запуск основных циклов клиента SCCM (ConfigMgr).
.DESCRIPTION
    Вызывает стандартные расписания агента Configuration Manager через CIM (root\ccm:SMS_Client)
    для ускорения получения политик, оценки развертываний и инвентаризации.
.PARAMETER Action
    Набор циклов: All (все основные), Policy (политики и приложения), Updates (обновления ПО), Inventory (инвентаризация).
#>

[CmdletBinding()]
param(
    [ValidateSet('All', 'Policy', 'Updates', 'Inventory')]
    [string]$Action = 'All'
)

$Schedules = @{
    'MachinePolicyRequest'    = '{00000000-0000-0000-0000-000000000021}'
    'MachinePolicyEvaluation' = '{00000000-0000-0000-0000-000000000022}'
    'AppDeploymentEvaluation' = '{00000000-0000-0000-0000-000000000121}'
    'HardwareInventory'       = '{00000000-0000-0000-0000-000000000001}'
    'SoftwareInventory'       = '{00000000-0000-0000-0000-000000000002}'
    'SoftwareUpdatesScan'     = '{00000000-0000-0000-0000-000000000113}'
    'SoftwareUpdatesDeploy'   = '{00000000-0000-0000-0000-000000000108}'
}

$SelectedKeys = switch ($Action) {
    'Policy'    { @('MachinePolicyRequest', 'MachinePolicyEvaluation', 'AppDeploymentEvaluation') }
    'Updates'   { @('MachinePolicyRequest', 'SoftwareUpdatesScan', 'SoftwareUpdatesDeploy') }
    'Inventory' { @('HardwareInventory', 'SoftwareInventory') }
    'All'       { $Schedules.Keys }
}

foreach ($Key in $SelectedKeys) {
    $ScheduleID = $Schedules[$Key]
    try {
        $null = Invoke-CimMethod -Namespace 'root\ccm' -ClassName 'SMS_Client' -MethodName 'TriggerSchedule' -Arguments @{ sScheduleID = $ScheduleID } -ErrorAction Stop
        Write-Output "[OK] Запущен цикл: $Key ($ScheduleID)"
    }
    catch {
        Write-Warning "[FAIL] Ошибка запуска цикла $Key ($ScheduleID): $_"
    }
}
