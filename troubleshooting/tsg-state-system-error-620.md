# Troubleshooting Guide (TSG): Ошибка SMS_STATE_SYSTEM (Message ID 620 / SQL Error 515)

Руководство по диагностике и устранению критической ошибки компонента **SMS_STATE_SYSTEM** при выполнении фоновой задачи `Office Addin Summary Task` (`dbo.spOfficeAddinSummaryTask`).

---

## 1. Симптомы и первопричина

### Симптомы
* В консоли SCCM (ConfigMgr) компонент **`SMS_STATE_SYSTEM`** переходит в состояние **Critical** с повторяющимся сообщением **Message ID 620**.
* В журнале сервера сайта `statesys.log` фиксируется сбой хранимой процедуры `spOfficeAddinSummaryTask`:
  ```text
  *** exec spOfficeAddinSummaryTask NULL, 0x0000000000000000
  *** [Microsoft][ODBC Driver 18 for SQL Server][SQL Server]Cannot insert the value NULL into column 'IdHash', table 'tempdb.dbo.#AddInTemp...'; column does not allow nulls. INSERT fails.
  Task 'Office Addin Summary Task' failed after running for 15 seconds.
  ```

### Первопричина
1. Клиенты периодически присылают данные аппаратной инвентаризации надстроек Office (`CCM_OfficeAddin`) с `NULL`-значениями в обязательных полях.
2. Хранимая процедура `dbo.spOfficeAddinSummaryTask` переносит записи из таблицы `dbo.OFFICE_ADDIN_DATA` во временную таблицу `#AddInTemp`, где установлено ограничение `NOT NULL` на 5 столбцов:
   * `Architecture00`
   * `IdHash00`
   * `FriendlyNameHash00`
   * `FriendlyName00`
   * `FileVersion00`
3. **Профилактика в Client Settings:** В настройках аппаратной инвентаризации (`Administration -> Client Settings -> Hardware Inventory -> Set Classes -> CCM_OfficeAddin`) категорически запрещено выборочно снимать галочки с этих 5 обязательных полей. Допускается либо включение всех 5 полей одновременно, либо полное отключение класса `CCM_OfficeAddin`.

---

## 2. Диагностика в SQL Server (Read-Only)

Выполните запрос в SQL Server Management Studio (SSMS) в контексте базы данных сайта (`CM_<SiteCode>`) для выявления некорректных записей:

```sql
USE [CM_<SiteCode>];
GO

SELECT 
    SD.Name0 AS [ComputerName],
    SD.Client_Version0 AS [ClientVersion],
    OA.*
FROM dbo.OFFICE_ADDIN_DATA OA
LEFT JOIN dbo.System_Disc SD ON OA.MachineID = SD.ItemKey
WHERE OA.Architecture00 IS NULL
   OR OA.IdHash00 IS NULL
   OR OA.FriendlyNameHash00 IS NULL
   OR OA.FriendlyName00 IS NULL
   OR OA.FileVersion00 IS NULL;
GO
```

---

## 3. Устранение проблемы (Очистка NULL-записей и защита процедуры)

Выполните скрипт в контексте базы данных сайта `CM_<SiteCode>` для удаления битых строк с `NULL` и добавления защитного фильтра `IS NOT NULL` в процедуру `dbo.spOfficeAddinSummaryTask`:

```sql
USE [CM_<SiteCode>];
GO

BEGIN TRANSACTION;

DELETE FROM dbo.OFFICE_ADDIN_DATA
WHERE Architecture00 IS NULL
   OR IdHash00 IS NULL
   OR FriendlyNameHash00 IS NULL
   OR FriendlyName00 IS NULL
   OR FileVersion00 IS NULL;

COMMIT TRANSACTION;
GO

DECLARE @Sql NVARCHAR(MAX);
SELECT @Sql = OBJECT_DEFINITION(OBJECT_ID('dbo.spOfficeAddinSummaryTask'));

IF @Sql IS NULL
BEGIN
    RAISERROR('Procedure dbo.spOfficeAddinSummaryTask not found!', 16, 1);
    RETURN;
END

IF @Sql NOT LIKE '%OA.IdHash00 IS NOT NULL%'
BEGIN
    SET @Sql = REPLACE(@Sql, 'CREATE PROCEDURE', 'ALTER PROCEDURE');
    SET @Sql = REPLACE(
        @Sql,
        'ISNULL(SD.Client0,0)=1',
        'ISNULL(SD.Client0,0)=1 AND OA.Architecture00 IS NOT NULL AND OA.IdHash00 IS NOT NULL AND OA.FriendlyNameHash00 IS NOT NULL AND OA.FriendlyName00 IS NOT NULL AND OA.FileVersion00 IS NOT NULL'
    );
    EXEC sp_executesql @Sql;
    PRINT 'Procedure dbo.spOfficeAddinSummaryTask patched successfully.';
END
ELSE
BEGIN
    PRINT 'Procedure already patched.';
END
GO

EXEC dbo.spOfficeAddinSummaryTask;
GO
```

> **Примечание:** После установки обновлений или хотфиксов сайта SCCM (ConfigMgr) штатная процедура `dbo.spOfficeAddinSummaryTask` перезаписывается стандартной версией. При повторном появлении ошибки 620 скрипт необходимо выполнить повторно.

---

## 4. Проверка результата

1. Откройте журнал `<SCCM_Install_Dir>\Logs\statesys.log` с помощью **CMTrace.exe** и убедитесь в появлении записи об успешном завершении задачи:
   ```text
   Task 'Office Addin Summary Task' completed successfully after running for ... seconds, with status 0.
   ```
2. В консоли SCCM перейдите в `Monitoring -> System Status -> Component Status`, нажмите правой кнопкой мыши по **`SMS_STATE_SYSTEM`** и выберите `Reset Counts -> All` (статус компонента вернётся в **OK**).
