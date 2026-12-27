<#
.SYNOPSIS
    Автоматическое определение метаданных дистрибутива (.msi / .exe) и заполнение $adtSession для PSAppDeployToolkit v4.
.DESCRIPTION
    Извлекает Vendor, ProductName, Version и Language напрямую из MSI через msi.dll (MsiOpenDatabase)
    либо по сигнатурам EXE-установщика (Inno Setup, NSIS, InstallShield, WiX Burn, WinRAR SFX),
    подбирает ключи тихой установки и предоставляет функцию универсального удаления Invoke-ADTAutoUninstall.
#>

Remove-Item Function:\Set-ADTSessionFromFiles -ErrorAction SilentlyContinue
Remove-Item Function:\Invoke-ADTAutoUninstall -ErrorAction SilentlyContinue

if (-not ([System.Management.Automation.PSTypeName]'MsiReader').Type) {
    Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;

public class MsiReader {
    [DllImport("msi.dll", CharSet = CharSet.Unicode)]
    static extern uint MsiOpenDatabase(string szDatabasePath, IntPtr szPersist, out IntPtr phDatabase);

    [DllImport("msi.dll", CharSet = CharSet.Unicode)]
    static extern uint MsiDatabaseOpenView(IntPtr hDatabase, string szQuery, out IntPtr phView);

    [DllImport("msi.dll", CharSet = CharSet.Unicode)]
    static extern uint MsiViewExecute(IntPtr hView, IntPtr hRecord);

    [DllImport("msi.dll", CharSet = CharSet.Unicode)]
    static extern uint MsiViewFetch(IntPtr hView, out IntPtr phRecord);

    [DllImport("msi.dll", CharSet = CharSet.Unicode)]
    static extern uint MsiRecordGetString(IntPtr hRecord, uint iField, StringBuilder szValueBuf, ref uint pcchValueBuf);

    [DllImport("msi.dll")]
    static extern uint MsiCloseHandle(IntPtr hAny);

    public static string GetProperty(string msiPath, string propertyName) {
        IntPtr hDb = IntPtr.Zero, hView = IntPtr.Zero, hRec = IntPtr.Zero;
        try {
            if (MsiOpenDatabase(msiPath, IntPtr.Zero, out hDb) != 0) return null;
            if (MsiDatabaseOpenView(hDb, "SELECT Value FROM Property WHERE Property = '" + propertyName + "'", out hView) != 0) return null;
            if (MsiViewExecute(hView, IntPtr.Zero) != 0) return null;
            if (MsiViewFetch(hView, out hRec) != 0) return null;

            uint size = 1024;
            StringBuilder sb = new StringBuilder((int)size);
            if (MsiRecordGetString(hRec, 1, sb, ref size) == 0) return sb.ToString();
            return null;
        }
        finally {
            if (hRec != IntPtr.Zero) MsiCloseHandle(hRec);
            if (hView != IntPtr.Zero) MsiCloseHandle(hView);
            if (hDb != IntPtr.Zero) MsiCloseHandle(hDb);
        }
    }
}
"@
}

function Set-ADTSessionFromFiles {
    param (
        [Parameter(Mandatory)]
        [hashtable]$Session,
        [string]$FilesPath = "$PSScriptRoot\Files",
        [string]$FilePath
    )

    $File = if ($FilePath) {
        Get-Item -Path $FilePath -ErrorAction SilentlyContinue
    }
    else {
        Get-ChildItem -Path $FilesPath -File -ErrorAction SilentlyContinue |
        Where-Object {$_.Extension -in '.exe', '.msi'} |
        Select-Object -First 1
    }

    if (-not $File) {
        Write-Warning "Дистрибутивы (.exe / .msi) не найдены."
        return
    }

    $Vendor = 'Unknown'
    $Name   = $File.BaseName
    $Ver    = '1.0.0'
    $Arch   = if ($File.Name -match 'x86_64|x64|amd64|win64|64-bit|64bit') {'x64'} elseif ($File.Name -match 'x86|win32|32-bit|32bit') {'x86'} else {'x64'}
    $Lang   = if ($File.Name -match '[_-]ru\b') {'RU'} else {'EN'}
    $Type   = 'Unknown'
    $Args   = '/S'

    if ($File.Extension -eq '.msi') {
        $Type = 'MSI'
        $Args = '/qn /norestart'

        $MsiVendor = [MsiReader]::GetProperty($File.FullName, 'Manufacturer')
        $MsiName   = [MsiReader]::GetProperty($File.FullName, 'ProductName')
        $MsiVer    = [MsiReader]::GetProperty($File.FullName, 'ProductVersion')
        $MsiLang   = [MsiReader]::GetProperty($File.FullName, 'ProductLanguage')

        if ($MsiVendor) {$Vendor = $MsiVendor.Trim()}
        if ($MsiName)   {$Name   = $MsiName.Trim()}
        if ($MsiVer)    {$Ver    = (($MsiVer.Trim() -split '[\s\-\(]') -replace '[^\d\.]', '').Trim('.')}
        if ($MsiLang -eq '1049') {$Lang = 'RU'}
    }
    else {
        $Info  = $File.VersionInfo
        $Fs    = [System.IO.File]::OpenRead($File.FullName)
        $Bytes = New-Object byte[] ([Math]::Min(2MB, $Fs.Length))
        [void]$Fs.Read($Bytes, 0, $Bytes.Length)
        $Fs.Dispose()
        $Text  = [System.Text.Encoding]::ASCII.GetString($Bytes) + [System.Text.Encoding]::Unicode.GetString($Bytes)

        if ($Text -match 'Inno Setup')                            {$Type = 'InnoSetup';     $Args = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'}
        elseif ($Text -match 'NullsoftInst')                      {$Type = 'NSIS';          $Args = '/S'}
        elseif ($Text -match 'InstallShield')                     {$Type = 'InstallShield'; $Args = '/s /v"/qn /norestart"'}
        elseif ($Text -match 'WiX Toolset|Windows Installer XML')   {$Type = 'WiX_Burn';      $Args = '/install /quiet /norestart'}
        elseif ($Text -match 'WinRAR SFX|RAR SFX')                {$Type = 'WinRAR_SFX';    $Args = '/S'}

        if ($Info.CompanyName)    {$Vendor = $Info.CompanyName.Trim()}
        if ($Info.ProductName)    {$Name   = $Info.ProductName.Trim()}
        if ($Info.ProductVersion) {
            $RawVer   = ($Info.ProductVersion.Trim() -split '[\s\-\(]')
            $CleanVer = ($RawVer -replace '[^\d\.]', '').Trim('.')
            if ($CleanVer) {$Ver = $CleanVer}
        }
        if ($Info.Language -match 'Russian|Русский') {$Lang = 'RU'}
    }

    if (-not $Session.AppVendor)                     {$Session.AppVendor       = $Vendor}
    if ($Session.AppName -eq '__NAME__')             {$Session.AppName         = $Name}
    if ($Session.AppVersion -eq '__VERSION__')       {$Session.AppVersion      = $Ver}
    if ($Session.AppArch -eq '__ARCH__')             {$Session.AppArch         = $Arch}
    if ($Session.AppLang -eq '__LANG__')             {$Session.AppLang         = $Lang}
    if ($Session.AppScriptDate -eq '__DATE__')       {$Session.AppScriptDate   = Get-Date -Format 'yyyy-MM-dd'}
    if ($Session.AppScriptAuthor -eq '__AUTHOR__')   {$Session.AppScriptAuthor = $env:USERNAME}

    $Session.InstallerFile = $File.Name
    $Session.InstallerType = $Type
    $Session.SilentArgs    = $Args

    $SuccessCodes = '@(' + ($Session.AppSuccessExitCodes -join ', ') + ')'
    $RebootCodes  = '@(' + ($Session.AppRebootExitCodes -join ', ') + ')'

    Write-Host "`$adtSession             = @{" -F 11
    Write-Host ("    AppVendor           = '{0}'" -f $Session.AppVendor)
    Write-Host ("    AppName             = '{0}'" -f $Session.AppName)
    Write-Host ("    AppVersion          = '{0}'" -f $Session.AppVersion)
    Write-Host ("    AppArch             = '{0}'" -f $Session.AppArch)
    Write-Host ("    AppLang             = '{0}'" -f $Session.AppLang)
    Write-Host ("    AppRevision         = '{0}'" -f $Session.AppRevision)
    Write-Host ("    AppSuccessExitCodes = {0}"   -f $SuccessCodes)
    Write-Host ("    AppRebootExitCodes  = {0}"   -f $RebootCodes)
    Write-Host ("    AppScriptVersion    = '{0}'" -f $Session.AppScriptVersion)
    Write-Host ("    AppScriptDate       = '{0}'" -f $Session.AppScriptDate)
    Write-Host ("    AppScriptAuthor     = '{0}'" -f $Session.AppScriptAuthor)
    Write-Host "}" -F 11
    Write-Host ("# Detected: [{0}] {1} | Args: {2}`n" -f $Session.InstallerType, $Session.InstallerFile, $Session.SilentArgs) -F 8
}

function Invoke-ADTAutoUninstall {
    param (
        [Parameter(Mandatory)]
        [hashtable]$Session
    )

    $Apps = Get-ADTApplication -Name $Session.AppName -Exact:$false
    if (-not $Apps) {return}

    foreach ($App in $Apps) {
        if ($App.WindowsInstaller -or $App.UninstallString -match 'msiexec') {
            Start-ADTMsiProcess -Action 'Uninstall' -ProductCode $App.ProductCode
        }
        elseif ($App.QuietUninstallString) {
            if ($App.QuietUninstallString -match '^"([^"]+)"\s*(.*)$') {
                Start-ADTProcess -FilePath $Matches[1] -ArgumentList $Matches[2]
            }
            else {
                $Parts = $App.QuietUninstallString -split '\s+', 2
                Start-ADTProcess -FilePath $Parts[0] -ArgumentList ($Parts[1] -join '')
            }
        }
        elseif ($App.UninstallString) {
            $CleanPath  = $App.UninstallString.Trim('"')
            $UninstArgs = switch -Regex ($CleanPath) {
                'unins\d+\.exe$' {'/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'}
                default          {if ($Session.InstallerType -eq 'InstallShield') {'/s /uninst'} else {'/S'}}
            }
            Start-ADTProcess -FilePath $CleanPath -ArgumentList $UninstArgs
        }
    }
}

if ($adtSession -is [hashtable]) {
    Set-ADTSessionFromFiles -Session $adtSession
}
