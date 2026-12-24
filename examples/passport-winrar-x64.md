# Паспорт пакета приложения SCCM (ConfigMgr): WinRAR (x64)

> Эталонный обезличенный пример заполнения [шаблона паспорта](../templates/passport-template.md) для EXE-установщика с **двумя Deployment Type** (основная установка ПО + пост-установочное применение файла лицензии через PowerShell).

## 1. Общие сведения о приложении
* **Наименование ПО:** `WinRAR`
* **Версия / Архитектура:** `7.23 / x64`
* **Категория / Папка в консоли:** `Default`
* **Тип пакета:** `Application`
* **Формат дистрибутива:** `EXE + PowerShell Script (CopyRegKey.ps1)`
* **Владелец / Заказчик (роль):** `Отдел стандартного ПО рабочих мест`
* **Ссылка на заявку (обезличенно):** `REQ-105418`

## 2. Расположение и контент
* **Исходный путь контента (DT 1 — Install):** `\\<SRV-FILESHARE>\Sources$\Apps\Default\WinRAR\7.23\`
* **Исходный путь контента (DT 2 — Register):** `\\<SRV-FILESHARE>\Sources$\Apps\Default\WinRAR\Reg\`
* **Целевая группа точек распространения (DP Group):** `DPG-ALL-WORKSTATIONS`
* **Размер пакета:** `~4 MB`
* **Требование к перезагрузке:** `Не требуется (определяется кодом возврата)`

## 3. Параметры Deployment Type 1: `Install` (Основной пакет)
* **Наименование типа развертывания:** `Install`
* **Контекст установки (Installation behavior):** `Install for system`
* **Требование к входу пользователя:** `Whether or not a user is logged on`
* **Видимость окна установки:** `Hidden`
* **Максимальное время выполнения (мин):** `15`
* **Разрешение восстановления пользователем (Deployment Settings):** `Включено (Allow end users to attempt to repair this application)`

### Команды установки, удаления и восстановления (`Install`)
* **Установка (Install program):**
  ```cmd
  "winrar-x64.exe" /S
  ```
* **Удаление (Uninstall program):**
  ```cmd
  "C:\Program Files\WinRAR\Uninstall.exe" /S
  ```
* **Восстановление (Repair program):**
  ```cmd
  "winrar-x64.exe" /S
  ```

## 4. Параметры Deployment Type 2: `Register` (Активация / Копирование ключа)
* **Наименование типа развертывания:** `Register`
* **Зависимость (Dependency):** Требует предварительного наличия DT `Install` (или назначается через Dependency на приложение).
* **Контекст установки (Installation behavior):** `Install for system`
* **Видимость окна установки:** `Hidden`

### Команды установки (`Register`)
* **Установка (Install program):**
  ```cmd
  powershell.exe -ExecutionPolicy Bypass -File "CopyRegKey.ps1"
  ```
* **Удаление / Восстановление:** `Не требуется (файл лицензии удаляется вместе с каталогом при деинсталляции основного пакета)`

## 5. Правила обнаружения (Detection Method)
* **Для DT 1 (`Install`):**
  * **Метод проверки:** `File System / Registry`
  * **Путь / Файл:** `%ProgramFiles%\WinRAR\WinRAR.exe` (или `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\WinRAR archiver`)
  * **Условие версии:** `Version >= 7.23.0.0`
* **Для DT 2 (`Register`):**
  * **Метод проверки:** `File System`
  * **Путь / Файл:** `%ProgramFiles%\WinRAR\rarreg.key` (наличие файла лицензии)

## 6. Коды возврата (Return Codes)

| Код | Тип в SCCM | Описание |
| :--- | :--- | :--- |
| `0` | Success | Успешная установка / удаление / восстановление / копирование ключа |
| `3010` | Soft Reboot | Успешная установка, требуется перезагрузка |
| `1618` | Fast Retry | Выполняется другая установка (повтор через 10 мин) |

## 7. Чек-лист тестирования на полигоне
- [x] Проверка тихой установки (`"winrar-x64.exe" /S`) из-под `NT AUTHORITY\SYSTEM`.
- [x] Проверка копирования файла лицензии (`rarreg.key`) в `%ProgramFiles%\WinRAR\` и отсутствия окна пробного периода при запуске.
- [x] Проверка тихого удаления (`"C:\Program Files\WinRAR\Uninstall.exe" /S`) через кнопку **«Удалить»** в Центре ПО (Software Center).
- [x] Проверка восстановления поверх установленной версии через кнопку **«Восстановить»** в Центре ПО.
