# Паспорт пакета приложения SCCM (ConfigMgr): Yandex Browser Корпоративный (PSADT v4)

> Эталонный обезличенный пример заполнения [шаблона PSADT](../templates/passport-psadt-template.md) с использованием **единого каталога контента** (Single Source of Truth) для развертывания на АРМ через PSAppDeployToolkit v4 и на серверы нативным MSI.

## 1. Общие сведения о приложении
* **Наименование ПО:** `Yandex Browser Корпоративный`
* **Версия / Архитектура:** `26.10.3.836 / x64`
* **Категория / Папка в консоли:** `Default`
* **Тип пакета:** `Application`
* **Формат дистрибутива:** `PSAppDeployToolkit v4 (Invoke-AppDeployToolkit.exe) + MSI (YandexBrowser_corp.msi)`
* **Владелец / Заказчик (роль):** `Отдел стандартного ПО рабочих мест`
* **Ссылка на заявку (обезличенно):** `REQ-105112`

## 2. Расположение и архитектура контента (без дублирования)
Чтобы исключить дублирование дистрибутива на файловом сервере и точках распространения (DP), используется единая папка версии с разделением точек входа:
* **Для АРМ (PSADT v4):** `\\<SRV-FILESHARE>\Sources$\Apps\Default\Yandex Browser Корпоративный\26.10.3.836\` *(корень PSADT с папками `Assets`, `Config`, `Files`, `PSAppDeployToolkit`)*
* **Для серверов (нативный MSI):** `\\<SRV-FILESHARE>\Sources$\Apps\Default\Yandex Browser Корпоративный\26.10.3.836\Files\` *(прямой путь к `YandexBrowser_corp.msi`)*
* **Целевая группа точек распространения (DP Group):** `DPG-ALL-WORKSTATIONS` / `DPG-ALL-SERVERS`
* **Размер пакета:** `~215 MB`

## 3. Параметры Deployment Type (Вариант А: АРМ — PSADT v4)
* **Наименование типа развертывания:** `Yandex Browser (PSADT)`
* **Контекст установки (Installation behavior):** `Install for system`
* **Требование к входу пользователя:** `Whether or not a user is logged on`
* **Взаимодействие с пользователем:** `Allow users to view and interact with the program installation`
* **Разрешение восстановления пользователем (Deployment Settings):** `Включено (Allow end users to attempt to repair this application)`

### Команды установки, удаления и восстановления (PSADT v4)
* **Установка (Install program):**
  ```cmd
  Invoke-AppDeployToolkit.exe -DeploymentType Install -DeployMode Interactive
  ```
* **Удаление (Uninstall program):**
  ```cmd
  Invoke-AppDeployToolkit.exe -DeploymentType Uninstall -DeployMode Silent
  ```
* **Восстановление (Repair program):**
  ```cmd
  Invoke-AppDeployToolkit.exe -DeploymentType Repair -DeployMode Interactive
  ```

## 4. Параметры Deployment Type (Вариант Б: Серверы — нативный MSI)
* **Наименование типа развертывания:** `Yandex Browser - Windows Installer (*.msi file)`
* **Контекст установки (Installation behavior):** `Install for system`
* **Видимость окна установки:** `Hidden`

### Команды установки, удаления и восстановления (MSI)
* **Установка (Install program):**
  ```cmd
  msiexec /i "YandexBrowser_corp.msi" /qn
  ```
* **Удаление (Uninstall program):**
  ```cmd
  msiexec /x "YandexBrowser_corp.msi" /qn
  ```
* **Восстановление (Repair program):**
  ```cmd
  msiexec /fa "YandexBrowser_corp.msi" /qn
  ```

## 5. Логирование и диагностика
* **Каталог логов PSADT:** `%WINDIR%\Logs\Software\`
* **Лог-файл обертки PSADT:** `Yandex_YandexBrowser_26.10.3.836_PSAppDeployToolkit_Install.log`

## 6. Правила обнаружения (Detection Method)
* **Метод проверки:** `Windows Installer (Product Code) / Registry`
* **Параметры детекции:**
  * Проверка наличия актуального `ProductCode` из `YandexBrowser_corp.msi` либо ключа в `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\` с условием `DisplayVersion >= 26.10.3.836`.

## 7. Чек-лист тестирования на полигоне
- [x] Проверка интерактивной установки на АРМ (`WKS-TEST-01`) через PSADT v4 с уведомлением о закрытии открытого браузера.
- [x] Проверка тихой установки на терминальный/тестовый сервер (`SRV-TEST-01`) из подкаталога `\Files`.
- [x] Проверка отсутствия дублирующих папок контента на файловом сервере.
- [x] Проверка кнопок **«Удалить»** и **«Восстановить»** в Центре ПО (Software Center).
