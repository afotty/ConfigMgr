# Runbook: Установка и обновление Microsoft Office 2024 LTSC из локального источника

Руководство по развертыванию, принудительному обновлению и автоматизации установки патчей **Microsoft Office 2024 LTSC** через **Office Deployment Tool (ODT)** и службу **Office Click-to-Run** в инфраструктуре SCCM (ConfigMgr).

---

## 1. Подготовка структуры каталогов дистрибутива

Разместите утилиту `setup.exe` (ODT), конфигурационный XML-файл и скачанные файлы ветки `Office\Data` в строго заданной структуре:

```text
<Package_Root_Folder>
├── setup.exe                   (Office Deployment Tool)
├── update.xml                  (Файл конфигурации развертывания)
└── Office
    └── Data
        └── 16.0.17932.21000    (Номер целевой сборки)
            ├── stream.x64.x-none.dat
            └── i640.cab, i641025.cab и др.
```

---

## 2. Создание конфигурационного файла `update.xml`

> **Примечание по обновлению существующих копий:** Если требуется обновить уже установленный Office без полной переустановки, вместо фиксированного номера сборки (`Version="16.0.17932.21000"`) в теге `<Add>` можно указать `Version="MatchInstalled"`. В этом режиме ODT автоматически определит разрядность, языковые пакеты и редакцию текущей копии Office.

### Вариант А. Локальная установка / обновление (для упаковки в пакет SCCM)
Используется при запуске из кэша клиента `ccmcache` (путь `SourcePath` не указывается или указывает на текущий каталог):

```xml
<Configuration>
  <Add Version="16.0.17932.21000" OfficeClientEdition="64" Channel="PerpetualVL2024">
    <Product ID="ProPlus2024Volume">
      <Language ID="ru-ru" />
      <Language ID="en-us" />
    </Product>
  </Add>
  <RemoveMSI />
  <Display Level="None" AcceptEULA="TRUE" />
</Configuration>
```

### Вариант Б. Сетевое развертывание и обновление из общей папки
```xml
<Configuration>
  <Add SourcePath="\\<SRV-FILESHARE>\Sources$\Apps\Office2024" Version="16.0.17932.21000" OfficeClientEdition="64" Channel="PerpetualVL2024">
    <Product ID="ProPlus2024Volume">
      <Language ID="ru-ru" />
    </Product>
  </Add>
  <Updates Enabled="TRUE" UpdatePath="\\<SRV-FILESHARE>\Sources$\Apps\Office2024" />
  <Display Level="None" AcceptEULA="TRUE" />
</Configuration>
```

---

## 3. Команды установки и принудительного обновления

### Метод 1. Установка / обновление через Office Deployment Tool (`setup.exe`)
Используется в поле **Install program** типа развертывания (Deployment Type) в SCCM:

```cmd
setup.exe /configure update.xml
```

### Метод 2. Принудительный вызов службы Click-to-Run (`OfficeC2RClient.exe`)
Если путь к локальному или сетевому источнику обновлений (`UpdatePath`) уже задан через групповую политику (GPO) или при первичной установке, немедленное обновление можно инициировать штатным клиентом Click-to-Run:

* **С отображением прогресса пользователю:**
  ```cmd
  "C:\Program Files\Common Files\microsoft shared\ClickToRun\OfficeC2RClient.exe" /update user displaylevel=true forceappshutdown=true
  ```
* **Полностью скрытый фоновый режим (для SCCM / скриптов автоматизации):**
  ```cmd
  "C:\Program Files\Common Files\microsoft shared\ClickToRun\OfficeC2RClient.exe" /update user displaylevel=false forceappshutdown=true
  ```

---

## 4. Правило обнаружения (Detection Method) для SCCM

* **Метод проверки:** `File System` или `Registry`
* **Параметры проверки файла:**
  * **Путь:** `%ProgramFiles%\Microsoft Office\root\Office16`
  * **Файл:** `OUTLOOK.EXE` (или `WINWORD.EXE`)
  * **Условие версии:** `Version >= 16.0.17932.21000`
