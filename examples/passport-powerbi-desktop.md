# Паспорт пакета приложения SCCM (ConfigMgr): MS Power BI Desktop (x64)

> Эталонный обезличенный пример заполнения [шаблона паспорта](../templates/passport-template.md) для регулярно обновляемого EXE-установщика с обязательным принятием EULA и записью логов в каталог клиента SCCM.

## 1. Общие сведения о приложении
* **Наименование ПО:** `MS Power BI Desktop`
* **Версия / Архитектура:** `2.160.1151.0 / x64`
* **Категория / Папка в консоли:** `Root (Applications)`
* **Тип пакета:** `Application`
* **Формат дистрибутива:** `EXE`
* **Владелец / Заказчик (роль):** `Отдел аналитики и отчётности`
* **Ссылка на заявку (обезличенно):** `REQ-105340`

## 2. Расположение и контент
* **Исходный путь контента (Source Path):** `\\<SRV-FILESHARE>\Sources$\Apps\MS Power BI Desktop\2.160.1151.0\`
* **Целевая группа точек распространения (DP Group):** `DPG-ALL-WORKSTATIONS`
* **Размер пакета:** `~480 MB`
* **Требование к перезагрузке:** `Не требуется (определяется кодом возврата)`

## 3. Параметры Deployment Type
* **Наименование типа развертывания:** `Install`
* **Контекст установки (Installation behavior):** `Install for system`
* **Требование к входу пользователя:** `Whether or not a user is logged on`
* **Видимость окна установки:** `Hidden`
* **Максимальное время выполнения (мин):** `120`
* **Разрешение восстановления пользователем (Deployment Settings):** `Включено (Allow end users to attempt to repair this application)`

### Команды установки, удаления и восстановления
> **Стандарт логирования:** Логи установщика записываются непосредственно в каталог клиентских логов SCCM (`%WINDIR%\CCM\Logs\`) для сквозного анализа через `CMTrace.exe`.

* **Установка (Install program):**
  ```cmd
  "PBIDesktopSetup_x64.exe" -quiet -norestart ACCEPT_EULA=1 -log "C:\Windows\CCM\Logs\PBID_Install.log"
  ```
* **Удаление (Uninstall program):**
  ```cmd
  "PBIDesktopSetup_x64.exe" -quiet -norestart -uninstall -log "C:\Windows\CCM\Logs\PBID_Uninstall.log"
  ```
* **Восстановление (Repair program):**
  ```cmd
  "PBIDesktopSetup_x64.exe" -quiet -norestart -repair -log "C:\Windows\CCM\Logs\PBID_Repair.log"
  ```

## 4. Правила обнаружения (Detection Method)
* **Метод проверки:** `Registry / File System`
* **Параметры детекции:**
  * **Ключ / Путь:** `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*` (или `%ProgramFiles%\Microsoft Power BI Desktop\bin\PBIDesktop.exe`)
  * **Условие версии:** `DisplayVersion >= 2.160.1151.0`

## 5. Зависимости и требования (Requirements & Dependencies)
* **Поддерживаемые ОС:** `Windows 10 (x64) / Windows 11 (x64) / Windows Server 2019+`
* **Минимальное свободное место на диске:** `2 GB`
* **Зависимости (Dependencies):** `Microsoft Edge WebView2 Runtime`
* **Замещение (Supersedence):** `Настраивается при выходе ежемесячного обновления`

## 6. Коды возврата (Return Codes)

| Код | Тип в SCCM | Описание |
| :--- | :--- | :--- |
| `0` | Success | Успешная установка / удаление / восстановление |
| `3010` | Soft Reboot | Успешная установка, требуется перезагрузка |
| `1641` | Hard Reboot | Инициирована перезагрузка установщиком |
| `1618` | Fast Retry | Выполняется другая установка (повтор через 10 мин) |

## 7. Чек-лист тестирования на полигоне
- [x] Проверка тихой установки (`Install`) с ключом `ACCEPT_EULA=1` и формированием `C:\Windows\CCM\Logs\PBID_Install.log`.
- [x] Проверка срабатывания правила обнаружения (`Detection Method`) после установки.
- [x] Проверка наличия и работы кнопок **«Удалить»** и **«Восстановить»** в Центре ПО (Software Center).
