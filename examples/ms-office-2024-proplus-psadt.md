# Паспорт приложения: MS Office 2024 ProPlus LTSC (PSADT 4.1.8)

## Общие сведения (Application)
* **Имя в SCCM:** MS Office 2024 ProPlus LTSC (PSADT)
* **Издатель (Publisher):** Microsoft
* **Версия (Software Version):** 16.0.17932.21056
* **Package ID / Deployment Type:** M010036D (MS Office 2024 ProPlus LTSC (PSADT))
* **Каталог исходников:** \\ds02\Distribute\PackageSource$\Applications\MS Office\MS Office 2024 ProPlus (PSADT)
* **Размер контента:** 3910 МБ (258 файлов)
* **Движок обёртки:** PSAppDeployToolkit v4.1.8 (нативный проброс UI без ServiceUI.exe)

## Настройки Deployment Type
* **Installation program:** Invoke-AppDeployToolkit.exe -DeploymentType Install -DeployMode Interactive
* **Uninstall program:** Invoke-AppDeployToolkit.exe -DeploymentType Uninstall -DeployMode Interactive
* **Repair program:** Invoke-AppDeployToolkit.exe -DeploymentType Repair -DeployMode Interactive
* **Installation behavior:** Install for system
* **Logon requirement:** Whether or not a user is logged on
* **Installation program visibility:** Hidden (обязательно, чтобы не всплывало консольное окно setup.exe)
* **Allow users to view and interact:** Снято (выключено)
* **Maximum allowed run time:** 60 мин

## Правило обнаружения (Detection Method)
* **Тип:** Registry (HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration)
* **Параметр:** VersionToReport (String)
* **Оператор и значение:** Greater than or equal to 16.0.17932.21000 (или 16.0.17932.21056)

## Особенности реализации в Invoke-AppDeployToolkit.ps1
1. **Секция ${D}adtSession:**
   * AppVendor = 'Microsoft'
   * AppName = 'Office 2024 ProPlus LTSC'
   * AppVersion = '16.0.17932.21056'
2. **Очистка ccmcache в Pre-Install:** После Show-ADTInstallationProgress выполняется очистка неактивных элементов UIResource.UIResourceMgr (${D}_.Location -ne $PSScriptRoot), чтобы пакет на 3.9 ГБ не упирался в 10% квоту кэша при последующих развёртываниях.
3. **Зачистка Click-to-Run при Uninstall:** После деинсталляции через ODT удаляется параметр VersionToReport из HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration и остатки каталога C:\Program Files\Microsoft Office для корректного сброса детекции.
4. **Кодировка и подпись:** Файл сохраняется строго в **UTF-8 с BOM** ([System.Text.UTF8Encoding]::new($true)) и подписывается через шлюз \\ds02\Projects\ScriptSigning\IN с принудительным запуском задачи \SBL\ScriptSigner на srv-sch01-1.rdleas.ru.