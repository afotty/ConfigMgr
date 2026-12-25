# Troubleshooting Guide (TSG): Диагностика и устранение сбоев Software Updates (In Progress / Error)

Практическое руководство по разбору застрявших развертываний обновлений ПО (`Software Updates`) в SCCM (ConfigMgr) по единому стандарту: **Диагностика → Устранение → Проверка результата**.

---

## 1. Сводная карта статусов, WMI-кодов и триггеров клиента

| Вкладка / Статус в консоли | StatusType / EnforcementID | Первопричина | Базовая стратегия |
| :--- | :--- | :--- | :--- |
| **In Progress:** `Waiting for restart` | `StatusType = 2`<br>`LastEnforcementID = 2` | Пакеты установлены; клиент ждёт открытия Maintenance Window (MW) для ребута либо в БД сайта застрял старый отчёт до ручного ребута. | Проверить `LastBoot` и флаги ОС (`PendingCBS`/`PendingWUA`). Если `True` — плановый ребут. Если `False` — триггеры `0108` + `0111`. |
| **In Progress:** `Pending system restart` | `StatusType = 2`<br>`LastEnforcementID = 5` | Перезагрузка требуется немедленно (код `3010` или флаг от другого деплоя/SSU), либо в БД осталась историческая запись при `0` требуемых KB. | Проверить `PendingCBS`/`PendingWUA` и `ClientSDK`. Ребут при `True`; при `False` — циклы `0021 -> 0113 -> 0108 -> 0111`. |
| **In Progress:** `Installing / Downloaded` | `StatusType = 2`<br>`LastEnforcementID = 1 / 3` | Контент скачан в `ccmcache` (ждёт MW) либо идёт активная фаза установки (`TiWorker.exe` / `TrustedInstaller`). | Проверить процесс `TiWorker.exe` и `WUAHandler.log`. Не ребутать при активном `TiWorker`; при простое вне MW — `InstallUpdates`. |
| **Error:** `0x87D00324` | `StatusType = 5`<br>`LastEnforcementID = 6` | *The application was not detected after installation completed.* В SUG остался заменённый (`Superseded`) пакет или произошёл откат транзакции CBS при перезагрузке. | Удалить `Superseded` KB из SUG, проверить `Get-HotFix` и `CBS.log`, пересоздать `SoftwareDistribution` и запустить установку. |
| **Error:** `0x87D00664` | `StatusType = 5`<br>`LastEnforcementID = 6` | *Updates handler job was cancelled.* Задача прервана закрытием MW или перезапуском `CcmExec` (зачастую `TrustedInstaller` доводит установку в фоне). | Проверить `WUAHandler.log` и флаги `PendingCBS`/`PendingWUA`. Если `True` — выполнить перезагрузку. |
| **Error:** `0x80240034` | `StatusType = 5`<br>`LastEnforcementID = 6` | *WU_E_DOWNLOAD_FAILED.* Сбой скачивания контента с DP/WSUS, границы (Boundaries) или битый кэш `SoftwareDistribution`. | Проверить `DataTransferService.log` / `CAS.log`, очистить очередь BITS и `SoftwareDistribution\Download`. |
| **Error:** `0x800F0922` / `0x800F081F` | `StatusType = 5`<br>`LastEnforcementID = 6` | *CBS_E_INSTALLERS_FAILED / SOURCE_NOT_FOUND.* Сбой компонентного хранилища WinSxS или нехватка места на диске. | Проверить свободное место на `C:\`, ошибки в `CBS.log` и выполнить `DISM /Online /Cleanup-Image /RestoreHealth`. |
| **App Error:** `5001` | `EnforcementState = 5001` | Конфликт детекции / остаточные ключи старых версий в ветках `Uninstall` реестра (HKLM / WOW6432Node / HKU). | Удалить устаревшие записи `Uninstall` и запустить цикл Hardware Inventory (`0001`). |

### Справочник WMI-триггеров клиента (`root\ccm:SMS_Client -> TriggerSchedule`)

| ScheduleID | Цикл клиента | Когда применять |
| :--- | :--- | :--- |
| `{00000000-0000-0000-0000-000000000021}` | Machine Policy Retrieval & Evaluation | После изменения состава SUG, исключений коллекций или параметров деплоймента. |
| `{00000000-0000-0000-0000-000000000113}` | Software Updates Scan Cycle | Пересканирование каталога WSUS после удаления `Superseded` KB или очистки `SoftwareDistribution`. |
| `{00000000-0000-0000-0000-000000000108}` | Software Updates Deployment Evaluation | Переоценка деплойментов и пересчёт комплаенса (после ребута или чистки кэша). |
| `{00000000-0000-0000-0000-000000000111}` | Send Unsent State Messages | Немедленная отправка накопленных State Messages (`TopicType 300/301`) на Management Point. |
| `{00000000-0000-0000-0000-000000000001}` | Hardware Inventory Cycle | После ручной чистки веток `Uninstall` в реестре (App Error `5001`). |

---

## 2. Вкладка `In Progress`

### 2.1. `Waiting for restart` / `Pending system restart` (`StatusType = 2`)
* **Диагностика (реестр, ОС, WMI):**
  ```powershell
  Invoke-Command -ComputerName '<SERVER>' -ScriptBlock {
      $RebootSDK = Invoke-CimMethod -Namespace 'root\ccm\ClientSDK' -ClassName 'CCM_ClientUtilities' -MethodName 'DetermineIfRebootPending' -EA 0
      [PSCustomObject]@{
          Server        = $env:COMPUTERNAME
          LastBoot      = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
          PendingCBS    = Test-Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
          PendingWUA    = Test-Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
          CCMRebootPend = $RebootSDK.RebootPending
          TiWorker      = [bool](Get-Process TiWorker -EA 0)
      }
      Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 4 HotFixID, Description, InstalledOn
  }
  ```
* **Устранение:**
  1. **Если `TiWorker = True`:** дождаться завершения установки (на Windows Server 2016/2019 накатка LCU занимает 15–40 минут), чтобы не вызвать откат транзакции CBS.
  2. **Если `TiWorker = False` и `PendingCBS / PendingWUA / CCMRebootPend = True`:** выполнить контролируемую перезагрузку (`shutdown.exe /r /f /t 0`; при ошибке Kerberos SPN `0x80090322` на IIS/NAV-узлах использовать RPC: `shutdown.exe /r /f /t 0 /m \\<SERVER>`), предварительно сверив хост со списком исключений (`Exclude`-коллекции).
  3. **Если флаги `False` (сервер уже перезагружен, но в БД сайта застряла старая запись):** запустить циклы `0108` и `0111`.

### 2.2. `Installing update(s)` / `Downloaded update(s)` (`StatusType = 2`)
* **Диагностика и принудительный запуск установки вне MW:**
  ```powershell
  Invoke-Command -ComputerName '<SERVER>' -ScriptBlock {
      Get-CimInstance -Namespace 'root\ccm\ClientSDK' -ClassName 'CCM_SoftwareUpdate' |
          Select-Object ArticleID, Name, EvaluationState, PercentComplete
      Get-Process TiWorker, TrustedInstaller -EA 0 | Select-Object Name, Id, CPU
      Get-Content 'C:\Windows\CCM\Logs\WUAHandler.log' -Tail 8
  }

  # Принудительный запуск установки скачанных обновлений:
  Invoke-Command -ComputerName '<SERVER>' -ScriptBlock {
      $Updates = @(Get-CimInstance -Namespace 'root\ccm\ClientSDK' -ClassName 'CCM_SoftwareUpdate')
      if ($Updates.Count -gt 0) {
          Invoke-CimMethod -Namespace 'root\ccm\ClientSDK' -ClassName 'CCM_SoftwareUpdatesManager' `
              -MethodName 'InstallUpdates' -Arguments @{ CCMUpdates = [ciminstance[]]\$Updates } | Out-Null
      }
  }
  ```

---

## 3. Вкладка `Error`

### 3.1. `0x87D00324` (*Not detected after installation completed*)
* **Диагностика на сервере сайта и клиенте:**
  ```powershell
  # 1. Поиск Superseded / Expired обновлений в проблемной SUG на сервере сайта:
  \$SugName = '<SUG_NAME>'
  Get-CMSoftwareUpdate -UpdateGroupName \$SugName -Fast |
      Where-Object { \(_.IsSuperseded -or\)_.IsExpired } |
      Select-Object ArticleID, LocalizedDisplayName, IsSuperseded, IsExpired

  # 2. Проверка установленных KB, WUAHandler.log и CBS.log на клиенте:
  Invoke-Command -ComputerName '<SERVER>' -ScriptBlock {
      Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 4 HotFixID, InstalledOn
      Select-String -Path 'C:\Windows\CCM\Logs\WUAHandler*.log' -Pattern '0x87D00324|0x800|Failed|Missing' | Select-Object -Last 8 -ExpandProperty Line
      Select-String -Path 'C:\Windows\Logs\CBS\CBS.log' -Pattern ', Error|Failed|0x800' | Select-Object -Last 10 -ExpandProperty Line
  }
  ```
* **Устранение:**
  1. Удалить из SUG все обновления с `IsSuperseded = True` или `IsExpired = True` (`Remove-CMSoftwareUpdateFromGroup`).
  2. На проблемном клиенте остановить `CcmExec` (`taskkill.exe /F /IM CcmExec.exe`) и службы `wuauserv`, `bits`, `cryptsvc`, переименовать `C:\Windows\SoftwareDistribution` в `.old`, запустить службы обратно и вызвать циклы `0021` -> `0113` -> `0108`.
  3. При подтверждённом откате в `CBS.log` выполнить `DISM /Online /Cleanup-Image /RestoreHealth` и `sfc /scannow`.

### 3.2. `0x87D00664` (*Updates handler job was cancelled*)
* **Суть:** Задание отменено из-за истечения времени окна обслуживания (MW) или перезапуска `CcmExec`, но сам `TrustedInstaller` часто завершает установку в фоне.
* **Решение:** Проверить `PendingCBS` / `PendingWUA` и `WUAHandler.log`. Если флаг перезагрузки выставлен (`True`) и `TiWorker.exe` завершён — выполнить перезагрузку. Для крупных LCU увеличить `Maximum Run Time` в свойствах обновления (до 60–120 мин).

### 3.3. `0x80240034` (*WU_E_DOWNLOAD_FAILED*)
* **Решение:** Проверить `DataTransferService.log` и `CAS.log`, очистить зависшие задания BITS (`Get-BitsTransfer -AllUsers | Remove-BitsTransfer`) и `C:\Windows\SoftwareDistribution\Download\*`, перезапустить `BITS` и `CcmExec`, затем запустить цикл сканирования `0113`.
