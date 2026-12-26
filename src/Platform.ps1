# Platform.ps1
# The only file that talks to Windows. Tests replace these functions with
# tests/FakePlatform.ps1, so every check can run on any computer.

$script:UdDataDir = $null

function Test-UdAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-UdNow { return (Get-Date) }

function Get-UdDataDir {
    if ($script:UdDataDir) { return $script:UdDataDir }
    $base = $env:LOCALAPPDATA
    if (-not $base) { $base = [IO.Path]::GetTempPath() }
    return (Join-Path $base 'update-doctor')
}

function Get-UdPaths {
    $sys = $env:SystemDrive
    if (-not $sys) { $sys = 'C:' }
    if ($sys -match '^[A-Za-z]:$') { $sys += '\' }
    $win = $env:SystemRoot
    if (-not $win) { $win = Join-Path $sys 'Windows' }
    return [pscustomobject]@{
        SystemDrive = $sys
        Windows = $win
        SoftwareDistribution = (Join-Path $win 'SoftwareDistribution')
        Catroot2 = (Join-Path $win 'System32\catroot2')
        CbsLog = (Join-Path $win 'Logs\CBS\CBS.log')
    }
}

function Get-UdOsInfo {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    return [pscustomobject]@{ Caption = [string]$os.Caption; Build = [string]$os.BuildNumber; Version = [string]$os.Version }
}

# ---------- Update history ----------

function Get-UdUpdateHistory {
    # Windows Update's own history (the list under Settings > Windows Update > Update history).
    # ResultCode: 1 in progress, 2 succeeded, 3 succeeded with errors, 4 failed, 5 aborted.
    param([int]$Count = 200)
    $session = New-Object -ComObject 'Microsoft.Update.Session'
    $searcher = $session.CreateUpdateSearcher()
    $total = $searcher.GetTotalHistoryCount()
    if ($total -le 0) { return @() }
    $out = @()
    foreach ($h in @($searcher.QueryHistory(0, [math]::Min($total, $Count)))) {
        if ($null -eq $h) { continue }
        $out += [pscustomobject]@{ Date = ([datetime]$h.Date).ToLocalTime(); Title = [string]$h.Title; HResult = [int64]$h.HResult; ResultCode = [int]$h.ResultCode; Operation = [int]$h.Operation }
    }
    return $out
}

function Get-UdFailureEvents {
    # Fallback: System log, source Microsoft-Windows-WindowsUpdateClient, event 20
    # ("Installation Failure"). Read from the event data fields, not the message text.
    param([int]$Days = 60)
    $filter = @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WindowsUpdateClient'; Id = 20; StartTime = (Get-Date).AddDays(-$Days) }
    $out = @()
    foreach ($e in @(Get-WinEvent -FilterHashtable $filter -ErrorAction SilentlyContinue)) {
        $code = $null; $title = ''
        try {
            $x = [xml]$e.ToXml()
            foreach ($d in $x.Event.EventData.Data) {
                if ($d.Name -eq 'errorCode') { $code = [string]$d.'#text' }
                if ($d.Name -eq 'updateTitle') { $title = [string]$d.'#text' }
            }
        } catch { }
        if ($code) { $out += [pscustomobject]@{ Date = $e.TimeCreated; Title = $title; Code = $code } }
    }
    return $out
}

# ---------- Restart, space, folders ----------

function Get-UdRebootFlags {
    # The three places Windows records that a restart is still needed.
    $flags = @()
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $flags += 'ComponentServicing' }
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $flags += 'WindowsUpdate' }
    try {
        $p = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name 'PendingFileRenameOperations' -ErrorAction Stop
        if ($p.PendingFileRenameOperations) { $flags += 'FileRename' }
    } catch { }
    return $flags
}

function Get-UdDrive {
    param([Parameter(Mandatory)][string]$Drive)
    $d = New-Object System.IO.DriveInfo($Drive)
    return [pscustomobject]@{ Name = $d.Name; Size = [int64]$d.TotalSize; Free = [int64]$d.AvailableFreeSpace }
}

function Get-UdFolderInfo {
    # Size and last change of a folder; files that cannot be read are skipped.
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return [pscustomobject]@{ Exists = $false; Size = [int64]0; LastWrite = $null } }
    $size = [int64]0
    $last = (Get-Item -LiteralPath $Path).LastWriteTime
    foreach ($f in @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue)) {
        $size += $f.Length
        if ($f.LastWriteTime -gt $last) { $last = $f.LastWriteTime }
    }
    return [pscustomobject]@{ Exists = $true; Size = $size; LastWrite = $last }
}

function Test-UdPath { param([Parameter(Mandatory)][string]$Path); return (Test-Path -LiteralPath $Path) }

function Rename-UdFolder {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$NewName)
    Rename-Item -LiteralPath $Path -NewName $NewName -ErrorAction Stop
}

function Get-UdFileTail {
    param([Parameter(Mandatory)][string]$Path, [int]$Lines = 400)
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    return @(Get-Content -LiteralPath $Path -Tail $Lines -ErrorAction SilentlyContinue)
}

# ---------- Services ----------

function Get-UdServiceStartType {
    # Returns Automatic, Manual, Disabled, or $null when the service does not exist.
    param([Parameter(Mandatory)][string]$Name)
    $s = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $s) { return $null }
    return [string]$s.StartType
}

function Get-UdServiceStatus {
    param([Parameter(Mandatory)][string]$Name)
    $s = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $s) { return $null }
    return [string]$s.Status
}

function Set-UdServiceStartType {
    param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][ValidateSet('Automatic', 'Manual', 'Disabled')][string]$StartType)
    Set-Service -Name $Name -StartupType $StartType -ErrorAction Stop
}

function Stop-UdService {
    param([Parameter(Mandatory)][string]$Name)
    Stop-Service -Name $Name -Force -ErrorAction Stop
}

function Start-UdService {
    param([Parameter(Mandatory)][string]$Name)
    Start-Service -Name $Name -ErrorAction Stop
}

# ---------- Registry and policy ----------

function Get-UdRegValue {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    try {
        $p = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop
        return [pscustomobject]@{ Exists = $true; Value = $p.$Name }
    } catch {
        return [pscustomobject]@{ Exists = $false; Value = $null }
    }
}

function Test-UdMetered {
    # True when Windows treats the current internet connection as metered.
    try {
        [void][Windows.Networking.Connectivity.NetworkInformation, Windows.Networking.Connectivity, ContentType = WindowsRuntime]
        $conn = [Windows.Networking.Connectivity.NetworkInformation]::GetInternetConnectionProfile()
        if (-not $conn) { return $null }
        $cost = [string]$conn.GetConnectionCost().NetworkCostType
        return ($cost -eq 'Fixed' -or $cost -eq 'Variable')
    } catch { return $null }
}

# ---------- Clock ----------

function Get-UdClockOffsetSeconds {
    # PC clock minus the time in a Microsoft web server's Date header. Accurate
    # to a second or two, which is enough to spot a clock that is minutes off.
    Add-Type -AssemblyName System.Net.Http
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromSeconds(10)
    try {
        $req = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Head, 'https://www.microsoft.com/')
        $resp = $client.SendAsync($req).GetAwaiter().GetResult()
        $server = $resp.Headers.Date
        if (-not $server) { return $null }
        return [math]::Round(((Get-Date).ToUniversalTime() - $server.Value.UtcDateTime).TotalSeconds)
    } catch {
        return $null
    } finally { $client.Dispose() }
}

# ---------- Repairs ----------

function Get-UdImageHealth {
    # DISM /CheckHealth (read-only): Healthy, Repairable or NonRepairable.
    $r = Repair-WindowsImage -Online -CheckHealth -ErrorAction Stop
    return [string]$r.ImageHealthState
}

function Invoke-UdDism {
    param([Parameter(Mandatory)][string[]]$Arguments)
    & dism.exe @Arguments | Out-Host
    return $LASTEXITCODE
}

function Invoke-UdSfc {
    & sfc.exe /scannow | Out-Host
    return $LASTEXITCODE
}
