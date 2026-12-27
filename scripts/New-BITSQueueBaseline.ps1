<#
.SYNOPSIS
    Создание Configuration Item и Configuration Baseline в SCCM (ConfigMgr)
    для автоматической очистки очередей BITS от телеметрии браузеров
    (Yandex Browser, Chrome Component Updater) и зависших заданий.

.NOTES
    Перед выполнением исходные скрипты Discovery и Remediation должны быть
    подписаны сертификатом Code Signing (политика AllSigned) через конвейер
    \\<SRV-FILESHARE>\Projects\ScriptSigning\IN\ -> OUT\.
#>

$ErrorActionPreference = 'Stop'
$WarningPreference     = 'Continue'

$CiName   = 'CI - BITS Queue Cleanup (Browsers Telemetry & Stale Jobs)'
$BlName   = 'BITS Queue Cleanup Baseline'
$DiscFile = 'FileSystem::\\<SRV-FILESHARE>\Sources$\CI\Discovery\CI_BITS_Discovery.ps1'
$RemFile  = 'FileSystem::\\<SRV-FILESHARE>\Sources$\CI\Remediation\CI_BITS_Remediation.ps1'

# 1. Создание Configuration Item (Windows OS)
$CI = New-CMConfigurationItem -Name $CiName -CreationType WindowsOS

# 2. Добавление Script Setting (Boolean) и правила соответствия с Remediation
$SetParams = @{
    InputObject               = $CI
    Name                      = 'BITS_Queue_Clean'
    DataType                  = 'Boolean'
    DiscoveryScriptLanguage   = 'PowerShell'
    DiscoveryScriptFile       = $DiscFile
    RemediationScriptLanguage = 'PowerShell'
    RemediationScriptFile     = $RemFile
    ValueRule                 = $true
    RuleName                  = 'Rule - BITS Queue Must Be Clean'
    ExpectedValue             = 'True'
    Remediate                 = $true
    NoncomplianceSeverity     = 'Warning'
}
Add-CMComplianceSettingScript @SetParams | Out-Null

# 3. Создание Configuration Baseline и привязка CI по числовому CI_ID
$CI = Get-CMConfigurationItem -Name $CiName -Fast
$BL = New-CMBaseline -Name $BlName -Description 'Автоочистка очередей BITS от телеметрии браузеров и зависших заданий'
Set-CMBaseline -Name $BlName -AddOSConfigurationItem $CI.CI_ID

# 4. Развертывание Baseline на целевую коллекцию с автоисправлением каждые 6 часов
$DeployParams = @{
    Name                  = $BlName
    CollectionName        = 'All Desktop and Server Clients'
    EnableEnforcement     = $true
    OverrideServiceWindow = $true
    Schedule              = (New-CMSchedule -RecurInterval Hours -RecurCount 6)
}
New-CMBaselineDeployment @DeployParams | Out-Null

Get-CMBaseline -Name $BlName -Fast | Select-Object LocalizedDisplayName, CIVersion, IsEnabled | Format-Table -AutoSize
