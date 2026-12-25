# Troubleshooting Guide (TSG): Ошибки SMTP/TLS в Power BI Report Server (SSRS) и очереди MS Exchange Transport

Практическое руководство по диагностике и устранению двух инфраструктурных проблем в почтовом и отчётном контурах:
1. Сбой отправки e-mail подписок в **Power BI Report Server / SSRS** из-за устаревших настроек TLS в .NET Framework (`SslProtocolType`).
2. Зависание службы **MSExchangeTransport** (`Stop Pending`), ошибка Back Pressure (`Event ID 25014`) и пересоздание раздутой базы очереди `mail.que` в кластере Exchange DAG (плюс защита от ошибок SMTP `452` и `421` при массовых рассылках).

---

## Часть 1. Ошибка SMTP / TLS (`SslProtocolType`) в Power BI Report Server / SSRS

### 1.1. Симптомы и первопричина
* **Симптомы:** При отправке отчётов по расписанию (E-mail подписки) в журнале `ReportServerService_*.log` фиксируется ошибка:
  ```text
  emailextension!WindowsService_...:: e ERROR: Error sending email. Exception: System.Net.Mail.SmtpException: Failure sending mail. ---> System.ArgumentException: The specified value is not valid in the 'SslProtocolType' enumeration. Parameter name: sslProtocolType
  ```
* **Первопричина:** На уровне ОС (SChannel) устаревшие протоколы TLS 1.0 и TLS 1.1 отключены, однако в реестре `.NET Framework v4.0.30319` не включено использование системных криптографических протоколов по умолчанию (`SchUseStrongCrypto` и `SystemDefaultTlsVersions`). В результате `SmtpClient` пытается установить соединение по заблокированному протоколу.

### 1.2. Диагностика и решение (PowerShell)
Выполните на сервере отчётов от имени администратора:

```powershell
# 1. Включение системных версий TLS (1.2 / 1.3) в ветках .NET Framework (x64 и WOW6432Node):
$NetPaths = @(
    'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\.NETFramework\v4.0.30319',
    'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\.NETFramework\v4.0.30319'
)

foreach ($Path in $NetPaths) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name 'SchUseStrongCrypto' -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -Path $Path -Name 'SystemDefaultTlsVersions' -Value 1 -PropertyType DWord -Force | Out-Null
}

# 2. Перезапуск службы сервера отчётов для применения настроек:
Restart-Service -Name 'PowerBIReportServer' -Force
# Для классического SSRS: Restart-Service -Name 'ReportServer' -Force
```

> **Важно:** Не применяйте массовое изменение `SchUseStrongCrypto` на серверах ролей **SCCM DP / SUP (WSUS)** без предварительной проверки Kerberos-аутентификации IIS.

---

## Часть 2. Зависание `MSExchangeTransport` (`Stop Pending`), Event ID 25014 и пересоздание `mail.que`

### 2.1. Симптомы и первопричина
* **Симптомы:**
  * Служба `MSExchangeTransport` зависает в состоянии `Stop pending` (на 10–15 минут) при перезапуске.
  * В журнале `Application` фиксируется **Event ID 25014**: *"The Microsoft Exchange Transport service is rejecting messages because the Checkpoint depth is high"*.
  * Файл базы очереди `mail.que` разрастается до 150–250+ ГБ (движок ESE не выполняет автоматическое сжатие файла после отправки писем).

### 2.2. Диагностика нод Exchange DAG (Read-Only в EMS)
```powershell
$ExServers = Get-ExchangeServer | Where-Object { $_.IsMailboxServer } | Sort-Object Name

$DagReport = foreach ($Srv in $ExServers) {
    $Name = $Srv.Name
    $Svc = Get-CimInstance -ComputerName $Name -ClassName 'Win32_Service' -Filter "Name='MSExchangeTransport'" -EA 0
    $DiskInfo = Invoke-Command -ComputerName $Name -ScriptBlock {
        $CfgPath = "$env:ExchangeInstallPath\Bin\EdgeTransport.exe.config"
        [xml]$Cfg = Get-Content -LiteralPath $CfgPath -EA 0
        $QPath = ($Cfg.configuration.appSettings.add | Where-Object { $_.key -eq 'QueueDatabasePath' }).value
        $LPath = ($Cfg.configuration.appSettings.add | Where-Object { $_.key -eq 'QueueDatabaseLoggingPath' }).value
        $Drv = ($QPath -split ':')[0] + ':'
        $Disk  = Get-CimInstance -ClassName 'Win32_LogicalDisk' -Filter "DeviceID='$Drv'" -EA 0
        [PSCustomObject]@{
            MailQueGB = [math]::Round((Get-Item -LiteralPath "$QPath\mail.que" -EA 0).Length / 1GB, 2)
            LogsCnt   = @(Get-ChildItem -Path $LPath -Filter '*.log' -EA 0).Count
            FreeGB    = if ($Disk) { [math]::Round($Disk.FreeSpace / 1GB, 1) } else { 0 }
        }
    } -EA 0

    $Queues = @(Get-Queue -Server $Name -EA 0)
    $Poison = ($Queues.Where{ $_.Identity -like '*\Poison' } | Measure-Object MessageCount -Sum).Sum
    $Active = ($Queues.Where{ $_.Identity -notlike '*\Poison' } | Measure-Object MessageCount -Sum).Sum

    [PSCustomObject]@{
        Server    = $Name
        Transport = if ($Svc) { $Svc.State } else { 'Unreachable' }
        MailQueGB = if ($DiskInfo) { $DiskInfo.MailQueGB } else { '-' }
        LogsCnt   = if ($DiskInfo) { $DiskInfo.LogsCnt } else { '-' }
        FreeGB    = if ($DiskInfo) { $DiskInfo.FreeGB } else { '-' }
        ActiveMsg = [int]$Active
        PoisonMsg = [int]$Poison
    }
}
$DagReport | ft -a
```

### 2.3. Безопасное пересоздание базы очереди `mail.que` (строго по одной ноде за раз)
```powershell
# Шаг 1. Перевод ноды в режим Draining (слив активных очередей на другие ноды DAG):
$Node = '<SRV-EXCH-NODE>'
Set-ServerComponentState -Identity $Node -Component HubTransport -State Draining -Requester Maintenance
Restart-Service -InputObject (Get-Service -ComputerName $Node -Name 'MSExchangeTransport') -Force

# Дождаться обнуления всех активных очередей (кроме Poison):
Get-Queue -Server $Node | Select-Object Identity, DeliveryType, Status, MessageCount | ft -a

# Шаг 2. Остановка службы, переименование папки Queue и создание чистой базы:
Invoke-Command -ComputerName $Node -ScriptBlock {
    Stop-Service -Name 'MSExchangeTransport' -Force
    while (Get-Process -Name 'EdgeTransport' -EA 0) { Start-Sleep -Seconds 2 }

    $QDir      = 'D:\Exchange\TransportRoles\data\Queue'
    $BackupDir = "D:\Exchange\TransportRoles\data\Queue_old_$(Get-Date -Format 'yyyyMMdd_HHmm')"
    if (Test-Path -LiteralPath $QDir) {
        Rename-Item -LiteralPath $QDir -NewName (Split-Path $BackupDir -Leaf)
    }
    Start-Service -Name 'MSExchangeTransport'
}

# Шаг 3. Возврат ноды в штатный режим (Active):
Set-ServerComponentState -Identity $Node -Component HubTransport -State Active -Requester Maintenance
Restart-Service -InputObject (Get-Service -ComputerName $Node -Name 'MSExchangeTransport') -Force
```
*(После подтверждения стабильной работы в течение 12–24 часов удалите резервный каталог `Queue_old_*`).*

### 2.4. Защита массовых рассылок (1С / ERP) от ошибок SMTP `452 4.3.1` и `421 4.4.1`
При массовой рассылке писем с вложениями по SMTP (порт 25) удержание одной непрерывной сессии приводит к двум сбоям:
* **`452 4.3.1 Insufficient system resources (UsedVersionBuckets)`:** срабатывание механизма *Back Pressure* из-за слишком быстрой заливки писем в очередь `mail.que`.
* **`421 4.4.1 Connection timed out (00:10:01)`:** принудительный обрыв сокета по достижении лимита длительности сессии `ConnectionTimeout` (по умолчанию 10 минут на Receive Connector).
* **Решение:** Внедрить в отправителе пакетное переподключение каждые 30–40 писем (или каждые 3 минуты) + обработку ошибки `452` с паузой 15–30 секунд и повтором, а на стороне Exchange при необходимости выделить отдельный Receive Connector для IP-адреса сервера рассылок с увеличенным `ConnectionTimeout` (`00:30:00`).
