# Паспорт пакета приложения SCCM (ConfigMgr) — PSAppDeployToolkit (PSADT)

> Шаблон для сложных развертываний с использованием обертки **PSAppDeployToolkit** (закрытие конфликтующих процессов, пользовательские уведомления, цепочки пред- и пост-установочных действий).

## 1. Общие сведения о приложении
* **Наименование ПО:** `<Vendor Name> <Application Name>`
* **Версия / Архитектура:** `<X.Y.Z> / <x64 | x86>`
* **Тип пакета:** `Application`
* **Формат дистрибутива:** `PSAppDeployToolkit (Invoke-AppDeployToolkit.exe)`
* **Версия шаблона PSADT:** `<3.10.x | 4.0.x>`
* **Владелец / Заказчик (роль):** `<Отдел / Бизнес-подразделение>`
* **Ссылка на заявку (обезличенно):** `REQ-XXXXXX`

## 2. Расположение и контент
* **Исходный путь контента (Source Path):** `\\<SRV-FILESHARE>\Sources$\Apps\<Vendor>\<AppName>\<Version>_PSADT\`
* **Целевая группа точек распространения (DP Group):** `<DPG-ALL-WORKSTATIONS>`
* **Размер пакета:** `<XX MB>`
* **Требование к перезагрузке:** `<Определяется кодом возврата PSADT | Принудительная>`

## 3. Параметры Deployment Type
* **Наименование типа развертывания:** `<AppName> <Version> - PSADT Deploy`
* **Контекст установки (Installation behavior):** `Install for system`
* **Требование к входу пользователя:** `Whether or not a user is logged on`
* **Взаимодействие с пользователем:** `Allow users to view and interact with the program installation` *(если включен UI PSADT при залогиненном пользователе)*
* **Максимальное время выполнения (мин):** `120`

### Команды установки, удаления и восстановления
* **Установка (Install program):**
  ```cmd
  Invoke-AppDeployToolkit.exe -DeploymentType "Install" -DeployMode "Interactive"
  ```
  *(Примечание: при отсутствии активной сессии пользователя PSADT автоматически переключается в режим `Silent`).*
* **Удаление (Uninstall program):**
  ```cmd
  Invoke-AppDeployToolkit.exe -DeploymentType "Uninstall" -DeployMode "Silent"
  ```
* **Восстановление (Repair program):**
  ```cmd
  Invoke-AppDeployToolkit.exe -DeploymentType "Repair" -DeployMode "Interactive"
  ```

## 4. Логика сценария PSADT (`Invoke-AppDeployToolkit.ps1`)
* **Pre-Installation (Подготовка):**
  * Проверка и закрытие запущенных процессов: `<process1.exe, process2.exe>` (с возможностью отложить установку `DeferTimes = 3`).
  * Проверка свободного места на диске: `<XXX MB>`.
  * Удаление конфликтующих или старых версий ПО.
* **Installation (Установка):**
  * Запуск основного инсталлятора из каталога `Files\`: `<setup.exe /S>` или `<package.msi /qn>`.
  * Применение конфигурационных файлов / лицензий / шаблонов настроек.
* **Post-Installation (Завершение):**
  * Удаление ярлыков с рабочего стола (`Public Desktop`), очистка временных файлов.
  * Запись кастомных ключей в реестр (при необходимости).

## 5. Логирование и диагностика
* **Каталог логов PSADT:** `%WINDIR%\Logs\Software\`
* **Имя лог-файла обертки:** `<Vendor>_<AppName>_<Version>_PSAppDeployToolkit_Install.log`
* **Лог основного MSI/EXE:** `<Vendor>_<AppName>_<Version>_MSI_Install.log`

## 6. Правила обнаружения (Detection Method)
* **Метод проверки:** `<Registry | File System | PowerShell Script>`
* **Параметры детекции:**
  * **Путь / Ключ:** `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\<Key>`
  * **Свойство / Значение:** `DisplayVersion >= <X.Y.Z>`

## 7. Специфичные коды возврата PSADT (Return Codes)

| Код | Тип в SCCM | Описание |
| :--- | :--- | :--- |
| `0` | Success | Успешное выполнение сценария PSADT |
| `3010` | Soft Reboot | Установка завершена, требуется перезагрузка |
| `1618` | Fast Retry | Занятость MSI / выполнение другой установки |
| `60012` | Fast Retry | Пользователь нажал **Отложить (Defer)** или истек таймаут окна UI PSADT |
| `60001`–`60011` | Failure | Внутренняя ошибка выполнения сценария PSADT (подробности в логе PSADT) |
