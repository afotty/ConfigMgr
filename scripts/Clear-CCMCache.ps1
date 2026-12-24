<#
.SYNOPSIS
    Безопасная очистка локального кэша клиента SCCM / ConfigMgr (ccmcache).
.DESCRIPTION
    Использует штатный COM-объект UIResource.UIResourceMgr для удаления элементов кэша,
    которые не использовались дольше указанного количества дней (по умолчанию 30 дней).
    Не затрагивает активные или закрепленные (Persist) пакеты.
.PARAMETER OlderThanDays
    Минимальный возраст элемента кэша в днях с момента последнего обращения (0 = очистить всё доступное).
#>

[CmdletBinding()]
param(
    [int]$OlderThanDays = 30
)

try {
    $UIResourceMgr = New-Object -ComObject 'UIResource.UIResourceMgr'
    $CacheInfo     = $UIResourceMgr.GetCacheInfo()
    $CacheElements = $CacheInfo.GetCacheElements()

    $CutoffDate   = (Get-Date).AddDays(-$OlderThanDays)
    $DeletedCount = 0
    $FreedSizeMB  = 0

    foreach ($Element in $CacheElements) {
        if ($Element.LastReferenceTime -lt $CutoffDate) {
            $SizeMB = [math]::Round($Element.ContentSize / 1024, 2)
            Write-Output "Удаление элемента кэша: ID=$($Element.ContentId), Размер=$($SizeMB) MB, Последнее обращение=$($Element.LastReferenceTime)"
            
            $CacheInfo.DeleteCacheElement($Element.CacheElementID)
            $DeletedCount++
            $FreedSizeMB += $SizeMB
        }
    }

    Write-Output "Очистка завершена. Удалено элементов: $DeletedCount. Освобождено места: $([math]::Round($FreedSizeMB, 2)) MB."
}
catch {
    Write-Error "Ошибка при обращении к COM-объекту UIResource.UIResourceMgr: $_"
    exit 1
}
