Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Enc = [Text.Encoding]::UTF8
if ($Host.Name -eq 'ConsoleHost') {[Console]::OutputEncoding = $Enc}
cls
$Start = Get-Date
$StrStart = $Start.ToString('HH:mm:ss')
Write-Host "User: $env:USERDOMAIN\$env:USERNAME | Start: $StrStart" -F 11

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Dom  = @('raw', 'githubusercontent', 'com') -join '.'
$Path = @('afotty', 'ConfigMgr', 'main', 'runbooks', 'sccm-operations-standards.md')
$Uri  = 'https://' + $Dom + '/' + ($Path -join '/')
$Wc   = New-Object System.Net.WebClient
$Wc.Encoding = $Enc
$Wc.Proxy.Credentials = [Net.CredentialCache]::DefaultNetworkCredentials
$Content = $Wc.DownloadString($Uri)
$Content | Set-Clipboard

Write-Host "Скопировано символов: $($Content.Length)" -F 10

$End = Get-Date
$Diff = ($End - $Start).ToString('mm\:ss')
$StrEnd = $End.ToString('HH:mm:ss')
Write-Host "End: $StrEnd | Прошло: $Diff" -F 11
