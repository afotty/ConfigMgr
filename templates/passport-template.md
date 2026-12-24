# Паспорт пакета приложения SCCM (ConfigMgr)

## 1. Общие сведения о приложении
* **Наименование ПО:** `<Vendor Name> <Application Name>`
* **Версия / Архитектура:** `<X.Y.Z> / <x64 | x86>`
* **Тип пакета:** `<Application | Package>`
* **Формат дистрибутива:** `<MSI | EXE | Script Wrapper (PSADT)>`
* **Владелец / Заказчик (роль):** `<Отдел / Бизнес-подразделение>`
* **Ссылка на заявку (обезличенно):** `REQ-XXXXXX`

## 2. Расположение и контент
* **Исходный путь контента (Source Path):** `\\<SRV-FILESHARE>\Sources$\Apps\<Vendor>\<AppName>\<Version>\`
* **Целевая группа точек распространения (DP Group):** `<DPG-ALL-SERVERS | DPG-WORKSTATIONS>`
* **Размер пакета:** `<XX MB>`
* **Требование к перезагрузке:** `<Не требуется | Определяется кодом возврата | Принудительная>`

## 3. Параметры Deployment Type
* **Наименование типа развертывания:** `<AppName> <Version> - Silent Install`
* **Контекст установки (Installation behavior):** `<Install for system | Install for user>`
* **Требование к входу пользователя:** `<Whether or not a user is logged on | Only when a user is logged on>`
* **Видимость окна установки:** `<Hidden | Normal>`
* **Максимальное время выполнения (мин):** `120`

### Команды установки, удаления и восстановления
> **Стандарт оформления:** Для всех новых пакетов обязательно заполнение всех трёх строк (`Install`, `Uninstall`, `Repair`), а также включение опции **«Allow end users to attempt to repair this application»** в настройках развертывания (Deployment Settings), чтобы в Центре ПО (Software Center) после установки были активны кнопки **«Удалить»** и **«Восстановить»**. *(В legacy-пакетах допускается наличие только `Install program`).*

* **Установка (Install program):**
  ```cmd
  msiexec.exe /i "<installer.msi>" /qn /norestart ALLUSERS=1 /L*v "%WINDIR%\Logs\Software\<AppName>_Install.log"
  ```
* **Удаление (Uninstall program):**
  ```cmd
  msiexec.exe /x "{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}" /qn /norestart /L*v "%WINDIR%\Logs\Software\<AppName>_Uninstall.log"
  ```
* **Восстановление (Repair program):**
  ```cmd
  msiexec.exe /fa "<installer.msi>" /qn /norestart /L*v "%WINDIR%\Logs\Software\<AppName>_Repair.log"
  ```


## 4. Правила обнаружения (Detection Method)
* **Метод проверки:** `<Windows Installer (Product Code) | Registry | File System | PowerShell Script>`
* **Параметры детекции:**
  * **Путь / Ключ / GUID:** `{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}` *(или `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\<Key>`)*
  * **Свойство / Значение:** `DisplayVersion >= <X.Y.Z>`

## 5. Зависимости и требования (Requirements & Dependencies)
* **Поддерживаемые ОС:** `<Windows 10 / Windows 11 / Windows Server 2019+>`
* **Минимальное свободное место на диске:** `<XXX MB>`
* **Зависимости (Dependencies):** `<Отсутствуют | .NET Desktop Runtime X.X | VC++ Redistributable>`
* **Замещение (Supersedence):** `<Не настроено | Замещает версию <X.Y.0> с опцией Uninstall>`

## 6. Коды возврата (Return Codes)

| Код | Тип в SCCM | Описание |
| :--- | :--- | :--- |
| `0` | Success | Успешная установка без перезагрузки |
| `1707` | Success | Успешная установка |
| `3010` | Soft Reboot | Успешная установка, требуется перезагрузка |
| `1641` | Hard Reboot | Инициирована перезагрузка установщиком |
| `1618` | Fast Retry | Выполняется другая установка MSI (повтор через 10 мин) |

## 7. Чек-лист тестирования на полигоне
- [ ] Проверка тихой установки (`Install`) из-под учетной записи `NT AUTHORITY\SYSTEM` (через `PsExec -i -s`).
- [ ] Проверка корректности срабатывания правила обнаружения (`Detection Method`) в `AppDiscovery.log`.
- [ ] Проверка установки через Центр программного обеспечения (Software Center) на тестовой ВМ (`SRV-TEST-01`).
- [ ] Проверка корректного удаления (`Uninstall`) и очистки следов в системе.
- [ ] Проверка обновления поверх предыдущей версии (Upgrade / Supersedence).
