# Runbook: Операционные стандарты SCCM (ConfigMgr) и разработка скриптов PowerShell 5.1 ISE

Регламент безопасной эксплуатации производственной среды **SCCM (ConfigMgr)**, стандарты разработки сценариев автоматизации на PowerShell 5.1 ISE и проверенные архитектурные паттерны.

---

## 1. Регламент безопасности и работы в продакшене

1. **Принцип Read-Only по умолчанию:** Любая диагностика начинается строго в режиме чтения. Изменяющие действия (деплои, правка коллекций, реестра, служб или БД) выполняются только после подтверждения на одном пилотном узле.
2. **Запрет на угадывание схем и путей:** Перед обращением к неизвестным классам WMI/CIM, SQL-таблицам или веткам реестра выполняется интроспекция (`Get-CimClass`, `INFORMATION_SCHEMA.COLUMNS`, `Test-Path`).
3. **Запрет массовых SPN-запросов:** Категорически запрещены массовые запросы `setspn -Q` / `setspn -F` по домену (вызывают срабатывание правил детектирования Kerberoasting в SIEM).
4. **Контроль исключений (`Exclude`-коллекции):** Перед автоматической перезагрузкой серверов обязательна сверка целевого списка с коллекциями исключений (`Exclude from Updates`) и узлами с ручным регламентом обслуживания.
5. **Оптимальная доставка контента (> 10 МБ):** Для распространения дистрибутивов размером более 10 МБ используется штатный `ccmcache` / Distribution Point либо параллельное копирование по SMB в `RunspacePool` (вместо медленного `Copy-Item -ToSession`).
6. **Конвейерная подпись скриптов (политика `AllSigned`):** Все PowerShell-скрипты (для `Configuration Items`, `Detection Methods` и пакетов) перед загрузкой в SCCM проходят обязательное подписание через файловый шлюз `\\<SRV-FILESHARE>\Projects\ScriptSigning\`: исходный `.ps1` помещается в каталог `IN\`, а подписанный файл с блоком `# SIG # Begin signature block` забирается из `OUT\` (время обработки — до 5 минут).

---

## 2. Стандарты разработки PowerShell 5.1 ISE

* **Кодировка и ширина строк:** В начале скрипта задаётся `[Console]::OutputEncoding = [System.Text.Encoding]::UTF8`. Максимальная ширина любой строки — **80–85 символов** (без горизонтального скролла в ISE).
* **Единая шапка и подвал:** Начало с cls, проверка ConsoleHost для UTF-8, вывод User и Start; финал с End (dd.MM.yyyy HH:mm:ss).
* **Числовые цвета консоли:** В Write-Host коды -F 0..15 (10=Green, 14=Yellow, 12=Red, 11=Cyan, 8=DarkGray).
* **Ролевые учётные данные:** $SRVCred (<DOMAIN>\adm.<user>) для серверов, $APMCred (<DOMAIN>\loc.<user>) для АРМ.
* **Прогресс-бар:** Stopwatch и Write-Progress со статусом '< прошло: mm:ss | осталось: mm:ss >' и закрытием -Completed.
* **Перенос длинных команд:** Выполняется исключительно через **Splatting (`@Params`)**. Использование символов переноса строки (бэктиков `` ` ``) запрещено.
* **Компактный синтаксис и производительность:** Используются быстрые методы коллекций `@(...).Where{...}`, `.ForEach{...}` и `[Array]::Sort()` вместо конвейерных командлетов там, где важна скорость. Фигурные скобки пишутся без пробелов внутри (`if ($Ok) {код}`).
* **Провайдер `CMSite` и префикс `FileSystem::`:** При работе из контекста диска сайта (`<SiteCode>:`) все локальные и сетевые пути указываются с префиксом `FileSystem::` (например, `FileSystem::\\<SRV-FILESHARE>\Share\`). Внутри удалённых сессий используется `Registry::HKEY_LOCAL_MACHINE\`.
* **Современный CIM без устаревшего WMI:** Строго `Get-CimInstance` и `Invoke-CimMethod`. Использование `Get-WmiObject` и `Win32_Product` запрещено.
* **StrictMode (требование ИБ):** Проверка переменных выполняется строго через Test-Path Variable:APMCred / Test-Path Variable:SRVCred (прямое обращение к необъявленной переменной запрещено).
* **Конвейер подписи ScriptSigner:** Скрипты для подписи сохраняются строго в UTF-8 с BOM ([System.Text.UTF8Encoding]::new($true)), копируются в \\ds02\Projects\ScriptSigning\IN, после чего запускается задача планировщика (schtasks.exe /Run /S srv-sch01-1.rdleas.ru /TN "\SBL\ScriptSigner") и выдерживается 3 сек после появления файла в OUT перед Move-Item.
* **Корень исходников и навигация из диска сайта:** Исходники лежат в \\ds02\Distribute\PackageSource$\Applications; при работе из (<SiteCode>:) для файловых операций используется Push-Location C:\ и Pop-Location в конце.
* **Консольный прогресс-бар:** Таймер < прошло: mm:ss | осталось: mm:ss > выводится напрямую через Write-Host (панель Write-Progress в ISE может не отображаться).
* **Очистка ccmcache в PSADT:** Для крупных пакетов в Pre-Install после Show-ADTInstallationProgress выполняется очистка элементов UIResource.UIResourceMgr (кроме текущего $PSScriptRoot).
* **Запрет .NET IO из диска сайта:** Из контекста диска сайта (<SiteCode>:) методы [System.IO.File] не поддерживают префикс FileSystem:: — используются только командлеты PowerShell (Get-Content, Set-Content, Select-String, Test-Path) с префиксом FileSystem:: или переход в C:\.
* **Автоподстановка логина АРМ:** Для запроса учётных данных рабочих станций используется $APMCred = Get-Credential $env:USERNAME.Replace('adm', 'loc').
* **PSADT 4.1.8+ без ServiceUI.exe:** Интерактивные окна пробрасываются нативно через Invoke-AppDeployToolkit.exe -DeployMode Interactive; устаревший ServiceUI.exe и галочка Allow users to view and interact запрещены, а Installation program visibility выставляется строго в Hidden (чтобы не всплывала консоль setup.exe).
* **Зачистка Click-to-Run при удалении:** После деинсталляции Office Click-to-Run удаляется параметр VersionToReport в ClickToRun\Configuration и остатки папки Program Files\Microsoft Office для корректного сброса детекции.
* **Безопасный перезапуск агента `CcmExec`:** Вместо `Stop-Service` / `Restart-Service` (риск зависания в `StopPending`) используется принудительное завершение процесса `taskkill.exe /F /IM CcmExec.exe` с последующим `Start-Service CcmExec`.
* **Асинхронный сетевой опрос:** Доступность порта WinRM (`TCP 5985`) проверяется быстрым `System.Net.Sockets.TcpClient` с таймаутом 200 мс, а параллельный опрос выполняется через `RunspacePool` с контролем таймаута и индикацией `Write-Progress`.
* **Единый канал вывода:** За один прогон используется строго один канал вывода — компактная таблица в консоль (`ft -a` / `fl *`), интерактивное окно `Out-GridView` (`ogv`) или экспорт CSV в сетевую папку с копированием пути в буфер (`Set-Clipboard`).

---

## 3. Эталонный 4-этапный шаблон обновления ПО на серверах с активными сессиями

Применяется на терминальных серверах (RDS) для корректного завершения пользовательских приложений перед обновлением:

```powershell
# 1/4 Подготовка и копирование установщика
$Sessions = New-PSSession -ComputerName $TargetServers -Credential $SRVCred -ThrottleLimit 8 -EA 0
Invoke-Command -Session $Sessions -ScriptBlock {
    New-Item -Path 'C:\Windows\Temp\App_Install' -ItemType Directory -Force | Out-Null
}
$Sessions.ForEach{
    $CopyParams = @{
        LiteralPath = 'FileSystem::\\<SRV-FILESHARE>\Sources$\Apps\<App>\setup.exe'
        Destination = 'C:\Windows\Temp\App_Install\'
        ToSession   = $_
        Force       = $true
    }
    Copy-Item @CopyParams
}

# 2/4 Уведомление активных пользовательских сессий через msg.exe (10 минут)
$AlertParams = @{
    Session = $Sessions; ThrottleLimit = 8
    ScriptBlock = {
        $Text = 'Внимание! Через 10 минут приложение будет закрыто для планового обновления. Сохраните данные!'
        $SessIds = @(Get-CimInstance Win32_Process -Filter "Name='app.exe'" -EA 0).SessionId | Select-Object -Unique
        $SessIds.ForEach{
            Start-Process -FilePath 'msg.exe' -ArgumentList "$_ /TIME:600 `"$Text`"" -NoNewWindow -Wait
        }
    }
}
Invoke-Command @AlertParams | Out-Null

# 3/4 Технологическое ожидание (600 сек) с прогресс-баром
600..1 | ForEach-Object {
    $Left = [TimeSpan]::FromSeconds($_).ToString('mm\:ss')
    Write-Progress -Activity 'Ожидание' -Status "< прошло: 00:00 | осталось: $Left >" -PercentComplete ((600 - $_) / 6)
    Start-Sleep -Seconds 1
}
Write-Progress -Activity 'Ожидание' -Completed

# 4/4 Завершение процессов, установка обновления и очистка временных файлов
$InstallParams = @{
    Session = $Sessions; ThrottleLimit = 8
    ScriptBlock = {
        @(Get-CimInstance Win32_Process -Filter "Name='app.exe'" -EA 0).ForEach{
            Invoke-CimMethod -InputObject $_ -MethodName 'Terminate' -EA 0 | Out-Null
        }
        Start-Sleep -Seconds 3
        $Proc = Start-Process -FilePath 'C:\Windows\Temp\App_Install\setup.exe' -ArgumentList '/VERYSILENT /NORESTART' -Wait -PassThru
        Remove-Item -Path 'C:\Windows\Temp\App_Install' -Recurse -Force -EA 0
        [PSCustomObject]@{ Server = $env:COMPUTERNAME; ExitCode = $Proc.ExitCode }
    }
}
$Result = Invoke-Command @InstallParams
Remove-PSSession $Sessions
```

---

## 4. Обход ошибки Kerberos SPN (`0x80090322`) и перенос цепи сертификатов по DCOM

На серверах с веб-службами (IIS), где SPN `HTTP/<Server>` привязан к сервисной учётной записи, WinRM по Kerberos возвращает `0x80090322 (SEC_E_WRONG_PRINCIPAL)`. В таких случаях используется подключение по протоколу **DCOM** (`New-CimSessionOption -Protocol Dcom`) и прямой доступ к реестру через `StdRegProv` (в обход ограничения UAC на удалённый токен):

* **Перезагрузка узла через RPC:** `shutdown.exe /r /f /t 0 /m \\<SERVER>`
* **Перенос корневых (`Root`) и промежуточных (`CA`) сертификатов:** При сбоях проверки цифровой подписи инсталляторов (например, код `402` или `MSI 1603`) с эталонного сервера извлекается полная цепь доверия (`System.Security.Cryptography.X509Certificates.X509Chain`) и записывается через `StdRegProv.CreateKey` + `SetBinaryValue` в ветки `SOFTWARE\Microsoft\SystemCertificates\Root\Certificates\<Thumbprint>` и `CA\Certificates\<Thumbprint>` с системным заголовком Blob (`uint32 32`, `uint32 1`, `uint32 RawData.Length`, `byte[] RawData`).
## Чек-лист самоконтроля перед выводом PowerShell-кода (Strict Code Gate)
* **Запрет бэк-тиков (`) для переноса строк:** Перенос выполняется только через Splatting (@Params) либо после конвейера (|) или запятой (,).
* **Стиль однострочных if:** Только без пробелов внутри фигурных скобок: if (cond) {$Var = 'val'}; однострочные if/else запрещены (задавать дефолт переменной до if).
* **Короткие алиасы вывода:** Использовать строго ft -a, fl *, ogv (полные Format-Table и Out-GridView запрещены).
* **Имена свойств для ogv:** Запрещены точки (.) в именах полей PSCustomObject (иначе ogv отображает пустой столбец).
* **Параллельный WinRM-опрос:** Использовать нативный Invoke-Command -ComputerName $Names -Credential $SRVCred вместо RunspacePool; DNS резолвить до вызова Invoke-Command.
* **Таймер ожидания:** Вызывать Write-Progress через Splatting @ProgParams со статусом "< прошло: mm:ss | осталось: mm:ss >".
## Контекст среды и паттерны диагностики (ConfigMgr 2603)
* **Обязательная сверка с `reference/` перед написанием кода (Правило №0):** Запрещено использовать имена командлетов, параметров, классов WMI/CIM (`root\SMS\site_<SiteCode>`, `root\ccm*`) и их свойств без предварительной проверки по эталонным справочникам `reference/cm2603-cmdlets.md` и `reference/cm2603-wmi-classes.md` (или `Get-CimClass` / `Get-Command -Syntax`, если справочник недоступен). Для получения состава коллекции использовать `SMS_FullCollectionMembership` (свойства `CollectionID`, `ResourceID`, `Name`, `IsClient`), а не динамические классы `SMS_CM_RES_COLL_*`.

* **Версия и роль сайта:** Primary Site (ConfigMgr 2603), при старте ISE модуль загружается автоматически и переключает контекст на диск `<SiteCode>:`.
* **Переменные окружения на Site Server:** Для путей к логам и каталогу установки использовать `$env:SMS_LOG_PATH` и `$env:sccm` вместо хардкода путей.
* **SMB-шары при протухшем тикете:** При длинной RDP-сессии Kerberos-тикет на внешние шары может протухать (`Account restrictions`) — перед записью проверять `Test-Path` и при необходимости монтировать временный `New-PSDrive` с `Get-Credential`.
* **Кэш клиента (ccmcache):** В `SMS_G_System_LOGICAL_DISK` значения `Size` и `FreeSpace` хранятся в МБ. Ограничение `min(MaxMB, % диска)` и суточный `Minimum duration` (1440 мин) блокируют установку крупных пакетов (4–8 ГБ); условная очистка выполняется через COM-объект `UIResource.UIResourceMgr` (`DeleteCacheElementEx`).
* **Инвентаризация MS Edge на Windows 11:** Встроенный необновлённый Edge (`msedge.exe` 151.x–153.x) присутствует на диске, но не создаёт запись `Microsoft Edge` в ветке `Uninstall` (`SMS_G_System_INSTALLED_SOFTWARE`), пока не пройдёт обновление через SUP/WSUS или MSI.
* **Диагностика ADR (0x87D20417):** При падении загрузки в ADR проверять `ruleengine.log` и `PatchDownloader.log` в `$env:SMS_LOG_PATH` (и `C:\Windows\Temp\PatchDownloader.log`).
