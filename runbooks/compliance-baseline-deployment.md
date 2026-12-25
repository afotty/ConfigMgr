# Runbook: Настройка и развертывание Configuration Item и Configuration Baseline в SCCM (ConfigMgr)

Пошаговое руководство по созданию элементов конфигурации (**Configuration Item** с PowerShell-скриптами проверки `Discovery` и автоисправления `Remediation`), объединению их в базовую линию (**Configuration Baseline**) и развертыванию на коллекции устройств.

---

## 1. Шаг 1 — Создание Configuration Item (Элемент конфигурации)

Configuration Item содержит логику проверки соответствия (**Discovery Script**) и сценарий автоматического исправления (**Remediation Script**).

1. В консоли SCCM (ConfigMgr) перейдите в раздел:
   `Assets and Compliance -> Compliance Settings -> Configuration Items`
2. Нажмите правой кнопкой мыши и выберите **Create Configuration Item**.
3. **Вкладка General:**
   * **Name:** понятное имя элемента (например, `CI - Software Version / System Health Control`).
   * **Type:** выберите `Windows Desktops and Servers (custom)`.
4. **Вкладка Supported Platforms:**
   * Отметьте целевые версии ОС Windows (рабочие станции и серверы).
5. **Вкладка Settings (настройка скриптов проверки и исправления):**
   * Нажмите **New...** (откроется окно *Create Setting*).
   * **Name:** имя параметра проверки.
   * **Setting type:** `Script`.
   * **Data type:** `Boolean` (логический тип: скрипт возвращает `$true` при соответствии или `$false` при обнаружении проблемы).
   * **Блок Discovery Script:** нажмите **Add Script...**, выберите язык `Windows PowerShell` и вставьте скрипт проверки (должен выводить в `STDOUT` строго `$true` или `$false`).
   * **Блок Remediation Script (optional):** нажмите **Add Script...**, выберите `Windows PowerShell` и вставьте скрипт исправления.
   * **Обязательное подписание (`AllSigned`):** Перед вставкой в мастер оба скрипта (`.ps1`) предварительно прогоняются через шлюз подписи `\\<SRV-FILESHARE>\Projects\ScriptSigning\IN\` → `OUT\` и вставляются целиком вместе с блоком `# SIG # Begin signature block`.

6. **Вкладка Compliance Rules (правила соответствия):**
   * Нажмите **New...** (откроется окно *Create Rule*).
   * **Name:** `Compliant Rule (Must be True)`.
   * **Selected setting:** выберите созданный параметр из Шага 5.
   * **Rule type:** `Value`.
   * **Условие:** `Equals` -> `True`.
   * **Критически важно:** установите галочку **Run the specified remediation script when this setting is noncompliant** (запускать исправление при несоответствии).
   * *(Опционально)*: установите галочку **Report noncompliance if this setting instance is not found**.
7. Завершите мастер создания (`Next -> Next -> Close`).

---

## 2. Шаг 2 — Создание Configuration Baseline (Базовая линия)

Configuration Baseline объединяет один или несколько элементов конфигурации (CI) для назначения на коллекции устройств.

1. Перейдите в `Assets and Compliance -> Compliance Settings -> Configuration Baselines`.
2. Нажмите на верхней панели **Create Configuration Baseline**.
3. **Name:** укажите имя базовой линии (например, `Baseline - System Health & Compliance`).
4. В блоке **Configuration data** нажмите **Add -> Configuration Items**, выберите созданный на Шаге 1 элемент конфигурации, нажмите **Add -> OK**.
5. Нажмите **OK** для сохранения базовой линии.

---

## 3. Шаг 3 — Развертывание (Deploy) базовой линии на коллекцию

1. Нажмите правой кнопкой мыши на созданный **Configuration Baseline** и выберите **Deploy**.
2. **Критически важно:** установите галочку **Remediate noncompliant rules when supported** (устранять несоответствия, если поддерживается). Без этого флага клиент будет только отправлять отчёт о несоответствии без запуска `Remediation Script`.
3. *(Опционально)*: отметьте **Allow remediation outside the maintenance window**, если исправление должно выполняться немедленно, не дожидаясь окна обслуживания (Maintenance Window).
4. **Collection:** нажмите **Browse** и выберите целевую коллекцию (сначала пилотную группу, затем основную).
5. **Schedule:** задайте расписание оценки (например, `Simple schedule -> Every 1 day` или каждые `4 hours` для оперативного контроля).
6. Нажмите **OK**.

---

## 4. Проверка и тестирование на пилотном клиенте

Чтобы проверить отработку базовой линии без ожидания планового цикла:

1. На тестовом клиенте откройте **Панель управления (Control Panel) -> Configuration Manager**.
2. На вкладке **Actions** запустите **Machine Policy Retrieval & Evaluation Cycle** (или вызовите WMI-триггер `{00000000-0000-0000-0000-000000000021}`), чтобы клиент получил политику.
3. Перейдите на вкладку **Configurations**, выделите назначенный **Configuration Baseline** и нажмите кнопку **Evaluate** (Оценить).
4. **Диагностика по логам клиента (`C:\Windows\CCM\Logs\`):**
   * `DCMReporting.log` / `DCMAgent.log` / `CIAgent.log` — загрузка политики базовой линии, оценка `Discovery Script` и запуск `Remediation Script`.
   * `ScriptProvider.log` — детали выполнения PowerShell-скриптов внутри Configuration Item и коды возврата.
