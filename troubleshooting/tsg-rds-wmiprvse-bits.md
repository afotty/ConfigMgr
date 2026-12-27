# Troubleshooting Guide (TSG): Оптимизация RDS-серверов под SCCM (WmiPrvSE CPU и очередь BITS)

Руководство по устранению двух типовых инфраструктурных проблем на многопользовательских терминальных серверах (RDS, 100+ сессий) с установленным клиентом SCCM (ConfigMgr):
1. Высокая нагрузка на CPU со стороны `WmiPrvSE.exe` и троттлинг WMI (`0x80041032`).
2. Блокировка загрузки обновлений SCCM (`5:Downloading` / `CCMDTS Job`) фоновыми заданиями телеметрии Яндекс Браузера в очереди BITS.

---

## Часть 1. Высокая нагрузка `WmiPrvSE.exe` и троттлинг WMI на RDS

### 1.1. Симптомы и корневые причины
* **Симптомы:** Потребление десятков тысяч секунд CPU процессом `WmiPrvSE.exe`; в журнале `Microsoft-Windows-WMI-Activity/Operational` фиксируются события **Event ID 5858** с ошибкой `ResultCode = 0x80041032` (*PossibleCause = Throttling Idle Tasks*).
* **Корневые причины:**
  1. **Заводские квоты WMI (`__ProviderHostQuotaConfiguration`):** лимиты по умолчанию (`ThreadsPerHost = 256`, `MemoryPerHost = 512 MB`) рассчитаны на одиночные ОС и быстро исчерпываются при 100+ пользовательских сессиях.
  2. **Шторм запросов от `SCNotification.exe` и GPO (RSoP):** в каждой терминальной сессии запускается агент уведомлений SCCM (`SCNotification.exe`), отправляющий повторяющиеся запросы `Select * From CCM_ClientAgentSettings` в `root\ccm\ClientSDK`.
  3. **Оверхед от перехватчиков API СКЗИ (КриптоПро CSP):** внутри системного процесса `WmiPrvSE.exe` загружаются библиотеки перехвата (`detoured.dll`, `cpsecur.dll`, `cpcrypt.dll`, `cpschan.dll`), многократно увеличивающие затраты CPU на каждый WMI-вызов.

### 1.2. Диагностика (Read-Only)
```powershell
Invoke-Command -ComputerName '<RDS_SERVER>' -ScriptBlock {
    # 1. Текущие квоты пула провайдеров WMI:
    Get-CimInstance -Namespace 'root' -ClassName '__ProviderHostQuotaConfiguration' |
        Select-Object ThreadsPerHost, MemoryPerHost, MemoryAllHosts, HandlesPerHost, ProcessLimitAllHosts

    # 2. Количество экземпляров SCNotification и проверка загрузки DLL СКЗИ в WmiPrvSE:
    Write-Host "Экземпляров SCNotification: $(@(Get-Process SCNotification -EA 0).Count)"
    Get-Process wmiprvse -EA 0 | ForEach-Object {
        $CryptoDlls = $_.Modules | Where-Object { $_.FileName -match 'Crypto Pro' }
        [PSCustomObject]@{
            PID             = $_.Id
            CPU_Sec         = [math]::Round($_.CPU, 1)
            CryptoProLoaded = ($CryptoDlls.Count -gt 0)
        }
    }
}
```

### 1.3. Устранение и профилактика
1. **Увеличение квот WMI в 4 раза и исключение `wmiprvse.exe` из перехвата СКЗИ:**
   ```powershell
   Invoke-Command -ComputerName '<RDS_SERVER>' -ScriptBlock {
       # 1. Увеличение квот __ProviderHostQuotaConfiguration:
       $Quota = Get-CimInstance -Namespace 'root' -ClassName '__ProviderHostQuotaConfiguration'
       $Quota.ThreadsPerHost       = 1024
       $Quota.MemoryPerHost        = 2147483648  # 2 GB
       $Quota.MemoryAllHosts       = 4294967296  # 4 GB
       $Quota.HandlesPerHost       = 8192
       $Quota.ProcessLimitAllHosts = 64
       Set-CimInstance -InputObject $Quota

       # 2. Добавление wmiprvse.exe в ExcludedApps КриптоПро AppCompat:
       $AppCompatPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Crypto Pro\Cryptography\CurrentVersion\AppCompat'
       if (Test-Path $AppCompatPath) {
           $Excluded = (Get-ItemProperty -Path $AppCompatPath -Name 'ExcludedApps' -EA 0).ExcludedApps
           if ($Excluded -notcontains 'wmiprvse.exe') {
               $NewExcluded = @($Excluded) + 'wmiprvse.exe' | Where-Object { $_ }
               Set-ItemProperty -Path $AppCompatPath -Name 'ExcludedApps' -Value $NewExcluded -Type MultiString
           }
       }
   }
   ```
   *(Примечание: для применения исключения `ExcludedApps` и новых квот требуется перезапуск службы `Winmgmt` в технологическое окно, с последующим запуском зависимых служб, включая `CcmExec`).*
2. **Отключение пользовательских уведомлений SCCM (`SCNotification.exe`) на ферме RDS:**
   * В консоли SCCM (`Administration -> Client Settings -> Create Custom Client Device Settings -> Computer Agent`) установите параметр **Display notifications for new deployments** в значение **No** и назначьте профиль на коллекцию серверов RDS. Служба `CcmExec.exe` продолжит штатно ставить обновления от имени `SYSTEM` без запуска `SCNotification.exe` в каждой пользовательской сессии.

---

## Часть 2. Блокировка загрузки обновлений SCCM (`5:Downloading`) заданиями BITS Яндекс Браузера

### 2.1. Симптомы и механизм сбоя
* **Симптомы:** Развёртывание обновлений или приложений зависает на этапе `5:Downloading` (например, на 26.6%), а в журнале `DataTransferService.log` прекращается прогресс передачи.
* **Причина:** При запуске Яндекс Браузера в каждой пользовательской сессии создаются фоновые задания BITS (`Yandex browser usage statistics`, `Yandex browser installation statistics`) для отправки отчётов на `https://yandex.ru`. На серверах без прямого доступа в интернет эти задания падают по таймауту (`Error` / `Queued`), заполняют системную очередь BITS десятками сбойных задач и блокируют системное задание SCCM (`CCMDTS Job`).

### 2.2. Диагностика и очистка очереди BITS
```powershell
Invoke-Command -ComputerName '<RDS_SERVER>' -ScriptBlock {
    Import-Module BitsTransfer
    # Просмотр текущей очереди BITS по всем пользователям:
    Get-BitsTransfer -AllUsers | Select-Object DisplayName, JobState, BytesTransferred, BytesTotal

    # Удаление ТОЛЬКО заданий телеметрии Яндекс Браузера (не затрагивая CCMDTS Job):
    Get-BitsTransfer -AllUsers | Where-Object { $_.DisplayName -like 'Yandex browser*' } | Remove-BitsTransfer

    # Перезапуск связки BITS и CcmExec для восстановления callback-синхронизации:
    Restart-Service -Name 'BITS' -Force
    taskkill.exe /F /IM CcmExec.exe 2>$null
    Start-Sleep -Seconds 3
    Start-Service -Name 'CcmExec'
    Start-Sleep -Seconds 5
    Get-BitsTransfer -AllUsers | Where-Object { $_.DisplayName -eq 'CCMDTS Job' } | Resume-BitsTransfer -Asynchronous -EA 0
}
```

### 2.3. Системное устранение через GPO (ADMX Яндекс Браузера)
Чтобы новые задания телеметрии не создавались повторно, отключите отправку статистики на уровне групповой политики (`Конфигурация компьютера -> Политики -> Административные шаблоны -> Яндекс -> Яндекс Браузер`):

| Параметр GPO | Ключ в реестре (`HKLM\SOFTWARE\Policies\YandexBrowser`) | Требуемое значение |
| :--- | :--- | :--- |
| Разрешить отправку статистики использования | `StatisticsReporting` (`REG_DWORD`) | `0` (Отключено) |
| Разрешить отправку отчётов о сбоях | `CrashesReporting` (`REG_DWORD`) | `0` (Отключено) |
| Отправлять статистику дистрибуции | `DistrStatisticsReporting` (`REG_DWORD`) | `0` (Отключено) |

