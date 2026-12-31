# ConfigMgr — База знаний, ранбуки и документация SCCM (ConfigMgr)

Обезличенный репозиторий с шаблонами паспортов приложений, эталонными примерами упаковки, операционными регламентами (Runbooks), руководствами по устранению неполадок (Troubleshooting Guides) и PowerShell-скриптами для **Microsoft Configuration Manager**.

## 📂 Структура репозитория

* **`templates/`** — стандартизированные шаблоны проектной и эксплуатационной документации:
  * [`passport-template.md`](templates/passport-template.md) — обезличенный шаблон паспорта приложения SCCM (MSI / EXE, стандарт трёх команд `Install`, `Uninstall`, `Repair`).
  * [`passport-psadt-template.md`](templates/passport-psadt-template.md) — шаблон паспорта для сложных установок на базе PSAppDeployToolkit (PSADT).
* **`examples/`** — эталонные заполненные примеры паспортов приложений:
  * [`passport-7zip-x64.md`](examples/passport-7zip-x64.md) — классический MSI-дистрибутив (7-Zip x64).
  * [`passport-yandex-browser-psadt.md`](examples/passport-yandex-browser-psadt.md) — гибридная схема PSADT v4 + нативный MSI с единым каталогом контента (Yandex Browser Корпоративный).
  * [`passport-powerbi-desktop.md`](examples/passport-powerbi-desktop.md) — регулярно обновляемый EXE (WiX Burn) с `ACCEPT_EULA=1` и логами в `%WINDIR%\CCM\Logs\` (MS Power BI Desktop).
  * [`passport-winrar-x64.md`](examples/passport-winrar-x64.md) — EXE с двумя Deployment Type: установка + пост-установочная активация через PowerShell (WinRAR x64).
* **`runbooks/`** — пошаговые регламенты и инструкции по администрированию:
  * [`sccm-operations-standards.md`](runbooks/sccm-operations-standards.md) — операционные стандарты эксплуатации SCCM, правила разработки под PowerShell 5.1 ISE, 4-этапный шаблон обновления с `msg.exe` и обход SPN по DCOM.
  * [`runbook-sccm.md`](runbooks/runbook-sccm.md) — типовой порядок развертывания ПО и работы с коллекциями.
  * [`oob-updates-wsus-import.md`](runbooks/oob-updates-wsus-import.md) — ручной импорт внеплановых обновлений (Out-of-Band, OOB) во WSUS и SCCM в закрытых контурах.
  * [`office-2024-ltsc-offline-update.md`](runbooks/office-2024-ltsc-offline-update.md) — установка и принудительное обновление Office 2024 LTSC через ODT и Click-to-Run.
  * [`compliance-baseline-deployment.md`](runbooks/compliance-baseline-deployment.md) — пошаговое создание и развертывание Configuration Item и Configuration Baseline.
* **`troubleshooting/`** — база знаний по диагностике и решению сбоев (TSG):
  * [`tsg-updates-inprogress-error.md`](troubleshooting/tsg-updates-inprogress-error.md) — диагностика и устранение сбоев Software Updates (`In Progress` и `Error`: `0x87D00324`, `0x87D00664`, `0x80240034`, `0x800F0922`, справочник триггеров).
  * [`tsg-updates-unknown.md`](troubleshooting/tsg-updates-unknown.md) — WQL-коллекция и пошаговое лечение статуса `Unknown` в развертываниях обновлений ПО (`CIDownloader`, `ResetPolicy`, `SoftwareDistribution`).
  * [`tsg-state-system-error-620.md`](troubleshooting/tsg-state-system-error-620.md) — устранение критической ошибки `SMS_STATE_SYSTEM` Message ID 620 / SQL Error 515 (`spOfficeAddinSummaryTask`).
  * [`tsg-rds-wmiprvse-bits.md`](troubleshooting/tsg-rds-wmiprvse-bits.md) — оптимизация RDS-серверов под SCCM: снижение нагрузки `WmiPrvSE.exe` (квоты WMI + КриптоПро + `SCNotification`) и устранение лимита очереди BITS (`Event ID 16400`).
  * [`tsg-packaging.md`](troubleshooting/tsg-packaging.md) — гайд по отладке пакетов, проверке правил детекции и анализу клиентских логов.
  * [`tsg-ssrs-exchange-smtp.md`](troubleshooting/tsg-ssrs-exchange-smtp.md) — устранение ошибок SMTP/TLS (`SslProtocolType`) в Power BI Report Server / SSRS и Back Pressure / `mail.que` в MS Exchange Transport.
* **`scripts/`** — служебные обезличенные PowerShell-скрипты:
  * [`Detect-Application.ps1`](scripts/Detect-Application.ps1) — универсальный шаблон скрипта обнаружения (Detection Method) по реестру.
  * [`Clear-CCMCache.ps1`](scripts/Clear-CCMCache.ps1) — безопасная очистка локального кэша клиента (`ccmcache`) через COM-объект.
  * [`Invoke-CMClientActions.ps1`](scripts/Invoke-CMClientActions.ps1) — принудительный запуск основных циклов клиента SCCM (ConfigMgr) через CIM.
  * [`AutoDetect-ADTSession.ps1`](scripts/AutoDetect-ADTSession.ps1) — автоопределение метаданных MSI/EXE и заполнение `$adtSession` для PSAppDeployToolkit v4.
  * [`New-BITSQueueBaseline.ps1`](scripts/New-BITSQueueBaseline.ps1) — развёртывание Configuration Item и Configuration Baseline для автоочистки очередей BITS от телеметрии браузеров и зависших заданий.
  * [`Get-CMRunbookStandards.ps1`](scripts/Get-CMRunbookStandards.ps1)
  * [`Publish-ConfigMgrRepo.ps1`](scripts/Publish-ConfigMgrRepo.ps1) — эталонная шпаргалка коммита и публикации репозитория. — загрузка актуального стандарта из GitHub в буфер обмена (с обходом прокси и Tls12).

- **reference/** — полные эталонные справочники командлетов и CIM/WMI-классов ConfigMgr 2603:

  * [`cm2603-cmdlets.md`](reference/cm2603-cmdlets.md) — полный справочник командлетов модуля ConfigurationManager и их синтаксис.
  * [`cm2603-wmi-classes.md`](reference/cm2603-wmi-classes.md) — справочник пространств имён, свойств и методов CIM/WMI (SMS Provider и клиент).

## 🛑 Правило №0 — Обязательная проверка синтаксиса до генерации кода

- **Запрет на написание кода вслепую:** перед выдачей любого командлета, параметра, метода или WMI/CIM-класса ИИ обязан свериться с эталонными справочниками в `reference/cm2603-cmdlets.md` и `reference/cm2603-wmi-classes.md`.
- **Интроспекция внутренних структур:** если справочник определяет тип параметра как сложный объект (например, `<hashtable>` или `<IResultObject>`), ИИ обязан сначала выполнить Read-Only интроспекцию его ключей/операций (`Get-Help -Examples`, `Get-Member`, анализ свойств объекта), и только после этого формировать скрипт изменения.

## 📋 Правила оформления и вывода скриптов

- **Неизменная шапка и подвал:** каждый PowerShell-скрипт обязан начинаться и заканчиваться строго по эталону без малейших изменений:
  - Шапка: `Write-Host "User  : $(whoami)" -F 10` и `Write-Host "Start : $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss')" -F 14`
  - Подвал: `Write-Host "End   : $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss')" -F 14`
- **Триггер «портянка»:** при запросе или ожидании объёмного вывода (ключевое слово `портянка`) запрещено выводить данные в консоль — скрипт обязан выгрузить результат в `.txt` файл в общую папку `\\srv-sccm-dp1\Public\Exch_RDP` в кодировке UTF-8 и скопировать полный путь к файлу в буфер обмена (`Set-Clipboard`).

## 🔒 Политика безопасности и обезличивания

Репозиторий является **публичным (`Public`)**. Перед публикацией любых материалов проводится обязательная санитизация данных. Запрещено размещать:
* Реальные имена серверов, контроллеров домена, точек распространения (DP) и коды сайтов (используются плейсхолдеры вида `<SRV-SCCM01>`, `<SiteCode>`).
* Внутренние доменные имена, IP-адреса и сетевые UNC-пути (`\\<SRV-FILESHARE>\Sources$`).
* Учетные записи, сервисные аккаунты, идентификаторы внутренних заявок и персональные данные.
