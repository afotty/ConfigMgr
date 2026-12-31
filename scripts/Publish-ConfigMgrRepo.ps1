<#
.SYNOPSIS
    Эталонная шпаргалка для сохранения изменений и публикации репозитория ConfigMgr на GitHub.
.PARAMETER CommitMessage
    Текст сообщения коммита (на английском языке).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$CommitMessage = 'Update ConfigMgr documentation and scripts'
)

cls
Set-StrictMode -Version Latest
if ($Host.Name -eq 'ConsoleHost') {[Console]::OutputEncoding = [Text.Encoding]::UTF8}
$ErrorActionPreference    = 'SilentlyContinue'
$WarningPreference        = 'SilentlyContinue'
Write-Host "User  : $(whoami)" -F 10
Write-Host "Start : $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss')" -F 14

$Repo = 'C:\---\ConfigMgr'
& git.exe -C $Repo add -A
& git.exe -C $Repo commit -m $CommitMessage | Out-Null
& git.exe -C $Repo push 2>&1
& git.exe -C $Repo status --short --branch

Write-Host "End   : $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss')" -F 14