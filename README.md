# ConfigMgr — База знаний и документация SCCM (ConfigMgr)

Обезличенный репозиторий с шаблонами паспортов приложений, регламентами развертывания (Runbooks), примерами, скриптами и руководствами по устранению неполадок (Troubleshooting Guides) для Microsoft Configuration Manager.

## 📂 Структура репозитория

* **`templates/`** — стандартизированные шаблоны проектной и эксплуатационной документации:
  * [`passport-template.md`](templates/passport-template.md) — обезличенный шаблон паспорта приложения SCCM (MSI / EXE).
  * [`passport-psadt-template.md`](templates/passport-psadt-template.md) — шаблон паспорта для сложных установок на базе PSAppDeployToolkit (PSADT).
    
* **`examples/`** — эталонные заполненные примеры документации:
  * [`passport-7zip-x64.md`](examples/passport-7zip-x64.md) — пример заполненного паспорта приложения (7-Zip x64, MSI).
  * [`passport-yandex-browser-psadt.md`](examples/passport-yandex-browser-psadt.md) — пример паспорта для PSADT v4 + нативного MSI с единым каталогом контента (Yandex Browser Корпоративный).
  * [`passport-powerbi-desktop.md`](examples/passport-powerbi-desktop.md) — пример паспорта для EXE-установщика с логированием в `%WINDIR%\CCM\Logs\` (MS Power BI Desktop).
  * [`passport-winrar-x64.md`](examples/passport-winrar-x64.md) — пример паспорта для EXE с двумя Deployment Type: установка + активация через PowerShell (WinRAR x64).

* **`runbooks/`** — пошаговые регламенты и инструкции по администрированию:
  * [`runbook-sccm.md`](runbooks/runbook-sccm.md) — типовой порядок развертывания ПО и работы с коллекциями.
    
* **`troubleshooting/`** — база знаний по диагностике и решению проблем (TSG):
  * [`tsg-packaging.md`](troubleshooting/tsg-packaging.md) — гайд по отладке пакетов, проверке правил детекции и анализу клиентских логов.
    
* **`scripts/`** — служебные обезличенные PowerShell-скрипты:
  * [`Detect-Application.ps1`](scripts/Detect-Application.ps1) — универсальный шаблон скрипта обнаружения (Detection Method) по реестру.
  * [`Clear-CCMCache.ps1`](scripts/Clear-CCMCache.ps1) — безопасная очистка локального кэша клиента (`ccmcache`) через COM-объект.
  * [`Invoke-CMClientActions.ps1`](scripts/Invoke-CMClientActions.ps1) — принудительный запуск основных циклов клиента SCCM (ConfigMgr) через CIM.
  * [`AutoDetect-ADTSession.ps1`](scripts/AutoDetect-ADTSession.ps1) — автоопределение метаданных MSI/EXE и заполнение `$adtSession` для PSAppDeployToolkit v4.

## 🔒 Политика безопасности и обезличивания

Репозиторий является **публичным (`Public`)**. Перед публикацией любых материалов проводится обязательная санитизация данных. Запрещено размещать:
* Реальные имена серверов, контроллеров домена, точек распространения (DP) и сайтов (используются плейсхолдеры вида `SRV-SCCM-01`, `SITE-CODE`).
* Внутренние доменные имена, IP-адреса и сетевые UNC-пути (`\\fileserver\share$`).
* Учетные записи, сервисные аккаунты, идентификаторы внутренних заявок и персональные данные.
