# FakePlatform.ps1
# Replaces every function in src/Platform.ps1 with a fake driven by $script:Fake,
# so the checks can be tested on any computer. All data is made up.

function Reset-UdFake {
    param([hashtable]$Options = @{})
    $script:Fake = @{
        Admin = $true
        Now = [datetime]'2026-12-20T10:00:00'
        Os = [pscustomobject]@{ Caption = 'Microsoft Windows 11 Home'; Build = '26200'; Version = '10.0.26200' }
        History = @()
        HistoryThrows = $false
        Events = @()
        EventsThrow = $false
        RebootFlags = @()
        Free = [int64]60GB
        Size = [int64]476GB
        StartTypes = @{ wuauserv = 'Manual'; bits = 'Manual'; cryptsvc = 'Automatic'; TrustedInstaller = 'Manual' }
        Status = @{ wuauserv = 'Running'; bits = 'Stopped'; cryptsvc = 'Running'; TrustedInstaller = 'Stopped' }
        Registry = @{}
        Metered = $false
        ClockOffset = 1
        ImageHealth = 'Healthy'
        Folders = @{ 'C:\Windows\SoftwareDistribution' = $true; 'C:\Windows\System32\catroot2' = $true }
        CacheSize = [int64]2GB
        SetupLog = @()
        Calls = New-Object System.Collections.ArrayList
        DismExit = 0
        SfcExit = 0
    }
    foreach ($k in $Options.Keys) { $script:Fake[$k] = $Options[$k] }
}

function Add-UdCall { param([string]$Text); [void]$script:Fake.Calls.Add($Text) }

function Test-UdAdmin { return [bool]$script:Fake.Admin }
function Get-UdNow { return $script:Fake.Now }
function Get-UdOsInfo { return $script:Fake.Os }

function Get-UdPaths {
    return [pscustomobject]@{
        SystemDrive = 'C:\'
        Windows = 'C:\Windows'
        SoftwareDistribution = 'C:\Windows\SoftwareDistribution'
        Catroot2 = 'C:\Windows\System32\catroot2'
        CbsLog = 'C:\Windows\Logs\CBS\CBS.log'
    }
}

function Get-UdUpdateHistory {
    if ($script:Fake.HistoryThrows) { throw 'The update service could not be reached.' }
    return @($script:Fake.History)
}
function Get-UdFailureEvents {
    param([int]$Days = 60)
    if ($script:Fake.EventsThrow) { throw 'The event log could not be read.' }
    return @($script:Fake.Events)
}

function Get-UdRebootFlags { return @($script:Fake.RebootFlags) }
function Get-UdDrive { param([string]$Drive); return [pscustomobject]@{ Name = 'C:\'; Size = $script:Fake.Size; Free = $script:Fake.Free } }

function Get-UdFolderInfo {
    param([string]$Path)
    if (-not $script:Fake.Folders[$Path]) { return [pscustomobject]@{ Exists = $false; Size = [int64]0; LastWrite = $null } }
    return [pscustomobject]@{ Exists = $true; Size = $script:Fake.CacheSize; LastWrite = $script:Fake.Now.AddDays(-2) }
}
function Test-UdPath { param([string]$Path); return [bool]$script:Fake.Folders[$Path] }
function Rename-UdFolder {
    param([string]$Path, [string]$NewName)
    if (-not $script:Fake.Folders[$Path]) { throw "Cannot find $Path" }
    foreach ($s in 'wuauserv', 'bits', 'cryptsvc') { if ($script:Fake.Status[$s] -eq 'Running') { throw "$s is still running and holds the folder." } }
    Add-UdCall ('rename ' + $Path + ' -> ' + $NewName)
    $script:Fake.Folders[$Path] = $false
    $script:Fake.Folders[($Path -replace '[^\\]+$', '') + $NewName] = $true
}
function Get-UdFileTail {
    param([string]$Path, [int]$Lines = 400)
    if ($Path -like '*Rollback*') { return @($script:Fake.SetupLog) }
    return @()
}

function Get-UdServiceStartType { param([string]$Name); return $script:Fake.StartTypes[$Name] }
function Get-UdServiceStatus { param([string]$Name); return $script:Fake.Status[$Name] }
function Set-UdServiceStartType {
    param([string]$Name, [string]$StartType)
    Add-UdCall ('starttype ' + $Name + ' ' + $StartType)
    $script:Fake.StartTypes[$Name] = $StartType
}
function Stop-UdService { param([string]$Name); Add-UdCall ('stop ' + $Name); $script:Fake.Status[$Name] = 'Stopped' }
function Start-UdService { param([string]$Name); Add-UdCall ('start ' + $Name); $script:Fake.Status[$Name] = 'Running' }

function Get-UdRegValue {
    param([string]$Path, [string]$Name)
    $k = $Path + '|' + $Name
    if ($script:Fake.Registry.ContainsKey($k)) { return [pscustomobject]@{ Exists = $true; Value = $script:Fake.Registry[$k] } }
    return [pscustomobject]@{ Exists = $false; Value = $null }
}

function Test-UdMetered { return $script:Fake.Metered }
function Get-UdClockOffsetSeconds { return $script:Fake.ClockOffset }
function Get-UdImageHealth { if ($null -eq $script:Fake.ImageHealth) { throw 'DISM is not available.' } return $script:Fake.ImageHealth }
function Invoke-UdDism { param([string[]]$Arguments); Add-UdCall ('dism ' + ($Arguments -join ' ')); return $script:Fake.DismExit }
function Invoke-UdSfc { Add-UdCall 'sfc /scannow'; return $script:Fake.SfcExit }
