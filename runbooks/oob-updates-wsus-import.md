# Runbook: Ручной импорт внеплановых обновлений (Out-of-Band, OOB) во WSUS и SCCM

Пошаговое руководство по поиску, ручному импорту метаданных, подготовке `.cab`-контейнеров контента и развертыванию внеплановых обновлений безопасности (Out-of-Band, OOB) в закрытых или изолированных контурах **SCCM (ConfigMgr)**.

---

## 1. Причина проблемы и подготовка SUP

* Внеплановые обновления (OOB) часто публикуются Microsoft изолированно и отсутствуют в стандартных каталогах автоматической синхронизации Software Update Point (SUP), а классический веб-импорт в консоли WSUS через Internet Explorer заблокирован политиками безопасности.
* **Проверка продуктов в SUP:** Перед импортом убедитесь, что в консоли SCCM (`Administration -> Site Configuration -> Sites -> Configure Site Components -> Software Update Point -> Products`) отмечены целевые ОС (например, `Windows Server 2016`, `Windows Server 2019`, `Microsoft Server Operating System-24H2`).

---

## 2. Шаг 1 — Скачивание `.msu` и получение `UpdateID` (GUID)

1. С рабочей станции с доступом в Интернет откройте **Microsoft Update Catalog** и найдите нужный номер `KB`.
2. Нажмите **Download** и скачайте файл `.msu`.
3. В окне скачивания нажмите правой кнопкой мыши по ссылке на файл `.msu` → **Копировать адрес ссылки** и извлеките уникальный `GUID` (`UpdateID`), зашитый в URL.
4. Скопируйте скачанный `.msu` в локальный каталог на сервере WSUS/SUP и основном сервере сайта (например, `D:\WSUS_Catalog\`).

---

## 3. Шаг 2 — Импорт метаданных во WSUS через PowerShell (.NET API)

Выполните на сервере WSUS/SUP (или удалённо с сервера сайта) от имени администратора:

```powershell
# Загрузка сборки управления WSUS
[void][Reflection.Assembly]::LoadWithPartialName('Microsoft.UpdateServices.Administration')

# Инициализация подключения к серверу WSUS по SSL (порт 8531)
$WsusServerName = '<SRV-WSUS-SUP.domain.local>'
$WsusPort       = 8531
$UseSsl         = $true

$WsusServer = [Microsoft.UpdateServices.Administration.AdminProxy]::GetUpdateServer($WsusServerName, $UseSsl, $WsusPort)

# Параметры импортируемого обновления
$UpdatePath = 'D:\WSUS_Catalog\<package_name.msu>'
$UpdateID   = '<XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX>'

# Импорт метаданных в базу SUSDB
$WsusServer.ImportUpdateFromCatalogSite($UpdateID, $UpdatePath)
Write-Host 'Метаданные обновления успешно импортированы во WSUS.' -ForegroundColor Green
```

---

## 4. Шаг 3 — Синхронизация Software Updates в SCCM

1. В консоли SCCM перейдите в `Software Library -> Software Updates -> All Software Updates`.
2. На верхней панели нажмите **Synchronize Software Updates** и подтвердите запуск.
3. Контролируйте ход синхронизации в журнале `<SCCM_Install_Dir>\Logs\wsyncmgr.log` через **CMTrace.exe** до появления записи:
   ```text
   Done synchronizing WSUS server <SRV-WSUS-SUP.domain.local>
   Updated X items in SMS database
   ```

---

## 5. Шаг 4 — Распаковка `.cab`-контейнера и переименование под хэш-имя

Мастер загрузки контента SCCM проверяет точное совпадение имени `.cab`-файла на диске с именем в манифесте Microsoft Update, а не локальный `.msu`.

1. В консоли SCCM (`All Software Updates`) найдите импортированный `KB` и откройте нижнюю вкладку **Content Information**.
2. Скопируйте из столбца **Source URL** точное длинное хэш-имя файла, оканчивающееся на `.cab` (например, `windows10.0-kbXXXXXXX-x64_<sha1_hash>.cab`).
3. На сервере сайта в каталоге `D:\WSUS_Catalog\` распакуйте исходный `.msu`:
   ```cmd
   expand -f:* "D:\WSUS_Catalog\<package_name.msu>" "D:\WSUS_Catalog"
   ```
4. Найдите извлечённый основной `.cab`-файл (наибольшего размера) и переименуйте его в скопированное хэш-имя из **Source URL**.

---

## 6. Шаг 5 — Загрузка в Deployment Package и развертывание

1. Кликните правой кнопкой мыши по обновлению в `All Software Updates` → **Download**.
2. Выберите целевой **Deployment Package** (или создайте новый).
3. На шаге **Download Location** выберите **Download software updates from a location on my network** и укажите **сетевой UNC-путь** к папке с подготовленным `.cab`:
   ```text
   \\<SRV-SCCM01>\d\$\WSUS_Catalog
   ```
   *(Указание локального пути `D:\...` вызовет ошибку доступа мастера).*
4. После завершения загрузки выполните **Deploy** обновления на целевую коллекцию, обязательно отметив флаг **Suppress restart on Servers** на вкладке *User Experience* для критичных серверов.
