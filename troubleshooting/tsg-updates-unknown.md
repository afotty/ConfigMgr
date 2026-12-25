# Troubleshooting Guide (TSG): Диагностика и лечение статуса Unknown в Software Updates

Пошаговое руководство по выявлению, дифференциальной диагностике и массовому устранению зависания устройств в статусе **Unknown** (`StatusType = 4` / `AssignmentStateDetecting`) в развертываниях обновлений ПО SCCM (ConfigMgr).

---

## 1. Динамическая коллекция для отслеживания устройств в `Unknown`

Класс WMI `SMS_CIDeploymentUnknownAssetDetails` хранит все развертывания на базе модели Configuration Items (обновления ПО, Baselines, политики безопасности). Чтобы отсечь фоновые глобальные политики и собирать **только устройства, зависшие в развертываниях обновлений ПО**, используется `INNER JOIN` с классом `SMS_UpdatesAssignment`.

* **Limiting Collection:** `All Desktop and Server Clients` (`SMSDM003`)
* **Параметр конструктора:** Включить опцию **Omit duplicate rows (`select distinct`)**.

```sql
select
    SMS_R_System.ResourceID,
    SMS_R_System.ResourceType,
    SMS_R_System.Name,
    SMS_R_System.SMSUniqueIdentifier,
    SMS_R_System.ResourceDomainORWorkgroup,
    SMS_R_System.Client
from 
    SMS_R_System
inner join 
    SMS_CIDeploymentUnknownAssetDetails
    on SMS_CIDeploymentUnknownAssetDetails.MachineID = SMS_R_System.ResourceID
inner join 
    SMS_UpdatesAssignment
    on SMS_UpdatesAssignment.AssignmentID = SMS_CIDeploymentUnknownAssetDetails.AssignmentID
where 
    SMS_R_System.ResourceID in (
        select ResourceID 
        from SMS_FullCollectionMembership 
        where CollectionID = "SMSDM003"
    )
```

---

## 2. Пошаговая методика диагностики (от сервера сайта к клиенту)

### Этап 1. Аудит состава Software Update Group (SUG) на сервере сайта
Массовое зависание клиентов в `Unknown` чаще всего вызвано наличием в SUG пакетов нецелевой архитектуры (например, `ARM64` для `x64`-систем) или устаревших служебных пакетов (`SSU` / `Adobe Flash Removal` прошлых лет), которые подвешивают движок оценки на свежих образах ОС:

```powershell
# 1. Сводка статусов по деплойменту (1=Compliant, 2=In Progress, 3=Error, 4=Unknown):
$AssignmentID = '<AssignmentID>'
Get-CimInstance -Namespace 'root\SMS\site_<SiteCode>' -ClassName 'SMS_SUMDeploymentAssetDetails' `
    -Filter "AssignmentID = \$AssignmentID" |
    Group-Object StatusType | Select-Object @{N='Status';E={
        switch (\$_.Name) { 1 {'Compliant'} 2 {'In Progress'} 3 {'Error'} 4 {'Unknown'} }
    }}, Count | ft -a

# 2. Проверка состава SUG на чужую архитектуру, Expired и Superseded пакеты:
Get-CMSoftwareUpdate -UpdateGroupName '<SUG_NAME>' -Fast |
    Select-Object ArticleID, LocalizedDisplayName, DatePosted, IsExpired, IsSuperseded, IsContentProvisioned | ft -a
```

* **Профилактика в ADR:** В свойствах правила автоматического развертывания (вкладка `Software Updates -> Title`) обязательно закреплять исключения `-ARM64`, `-x86`, `-Beta`, `-Dev` и ограничение по дате выпуска (`Date Released or Revised`).

### Этап 2. Дифференциальное сравнение «Проблемный клиент vs Рабочий клиент»
Сравнение одного зависшего (`Unknown`) и одного рабочего (`Compliant`) клиента из того же деплоя позволяет за 10 секунд локализовать расхождение по точке WSUS, сборке ОС, GPO или базовым KB:

```powershell
\(ProblemHost = '<PROBLEM_HOST>'\)WorkingHost = '<WORKING_HOST>'

Invoke-Command -ComputerName \$ProblemHost, \(WorkingHost -ScriptBlock {\)US = Get-CimInstance -Namespace 'root\ccm\SoftwareUpdates\WUAHandler' -ClassName 'CCM_UpdateSource' -EA 0
    \(OS = Get-ItemProperty 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion'\)WU = Get-ItemProperty 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -EA 0
    [PSCustomObject]@{
        Server          = \$env:COMPUTERNAME
        OSBuild         = "(OS.CurrentBuild).(OS.UBR)"
        ContentLocation = \$US.ContentLocation
        ContentVersion  = \$US.ContentVersion
        LastScanTime    = \$US.LastScanTime
        WUServerGPO     = \$WU.WUServer
    }
} | ft -a
```

### Этап 3. Сквозная трассировка логов клиента
При локальной диагностике цепочка анализа идёт строго в следующем порядке:
`UpdatesDeployment.log` → `UpdatesHandler.log` → `CIDownloader.log` → `ScanAgent.log` → `WUAHandler.log`.

---

## 3. Матрица ошибок и проверенные методы лечения

| Код / Симптом | Первопричина | Способ устранения |
| :--- | :--- | :--- |
| **`0` (Нет ошибки)** + старый `LastActiveTime` (> 14 дн.) | Клиент давно выключен, в отпуске или списан из AD. | Не трогать. Выйдет из `Unknown` после включения или очистки AD. |
| **`0` (Нет ошибки)** + свежий `LastActiveTime` или **`0x87D00314` / `0x87D00315` / `0x87D00215`** | Повреждены локальные метаданные CI в `CIDownloader` или в памяти `CcmExec` заблокирована старая задача (`OnPolicyModify`). | **Сброс кэша `CIDownloader` + `ResetPolicy(1)`** (см. скрипт ниже). |
| **`0x800703EE`** (*ERROR_FILE_INVALID*) | Повреждён локальный кэш обновлений Windows (`C:\Windows\SoftwareDistribution`). | Остановка служб, переименование `SoftwareDistribution` в `.old`, запуск служб и циклов `0113` + `0108`. |
| **`0x80080005`** (*CO_E_SERVER_EXEC_FAILURE*) | Зависла служба `wuauserv` или произошёл сбой DCOM при запуске агента обновлений. | Перезапуск `wuauserv`, `bits`, `cryptsvc` и вызов циклов `0021`, `0113`, `0108`. |
| **`0x80041005`** в `StateMessage.log` (`TopicType=503`) | Повреждённые неотправленные сообщения состояния (`CCM_StateMsg`) блокируют отчётность в консоль. | Удалить объекты `CCM_StateMsg` с `MessageSent -eq $false` в `root\ccm\statemsg`, перезапустить `CcmExec` и вызвать `0111`. |
| **`0x80073712`** (*COMPONENT_STORE_CORRUPT*) | Повреждено хранилище компонентов Windows (`WinSxS`). | Запустить `DISM /Online /Cleanup-Image /RestoreHealth` на клиенте. |

### Эталонный блок сброса зависшего кэша `CIDownloader` и политик клиента

> **Важно:** Для принудительной остановки `CcmExec` используйте `taskkill.exe /F /IM CcmExec.exe` вместо `Stop-Service` (избегает зависания службы в состоянии `StopPending`).

```powershell
Invoke-Command -ComputerName '<TARGET_HOST>' -ScriptBlock {
    taskkill.exe /F /IM CcmExec.exe 2>\$null
    Start-Sleep -Seconds 3
    Remove-Item -Path 'C:\Windows\CCM\CIDownloader\Data\*' -Recurse -Force -EA 0
    Remove-Item -Path 'C:\Windows\CCM\CIDownloader\Staging\*' -Recurse -Force -EA 0
    Start-Service -Name 'CcmExec'
    Start-Sleep -Seconds 15

    # Сброс локальных политик (uFlags = 1) и запуск циклов оценки:
    Invoke-CimMethod -Namespace 'root\ccm' -ClassName 'SMS_Client' -MethodName 'ResetPolicy' -Arguments @{ uFlags = [uint32]1 } | Out-Null
    Start-Sleep -Seconds 5

    '{00000000-0000-0000-0000-000000000021}',
    '{00000000-0000-0000-0000-000000000113}',
    '{00000000-0000-0000-0000-000000000114}',
    '{00000000-0000-0000-0000-000000000108}' | ForEach-Object {
        Invoke-CimMethod -Namespace 'root\ccm' -ClassName 'SMS_Client' -MethodName 'TriggerSchedule' -Arguments @{ sScheduleID = \$_ } | Out-Null
        Start-Sleep -Seconds 5
    }
}
```

---

## 4. Антипаттерны (что делать категорически запрещено)
1. **Не перекомпилировать все `*.mof` файлы по алфавиту:** ручная компиляция MOF без строгого порядка зависимостей разрушает схемы классов и права DACL в WMI (ошибки `Access is denied` и `0x8004108a`). При реальном повреждении репозитория WMI использовать только штатный `ccmrepair.exe`.
2. **Не перебирать все классы в `root\ccm\*`:** обращение к экземплярам абстрактных базовых классов WMI приводит к бесконечному зависанию PowerShell-скрипта.
3. **Не переустанавливать клиент SCCM при массовом сбое:** если в `Unknown` висят десятки машин, причина почти всегда в составе SUG / политиках на сервере сайта, а не в агентах.
