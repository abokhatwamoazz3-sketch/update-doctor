# Scan.ps1
# Reads everything the checks need, once. Each part is read on its own, so one
# failure (no admin rights, a missing log) never stops the rest.

$script:UdServices = [ordered]@{
    # Service name -> the start type Windows 10 and 11 ship with.
    wuauserv = @{ Label = 'Windows Update'; Default = 'Manual' }
    bits = @{ Label = 'Background Intelligent Transfer Service (BITS)'; Default = 'Manual' }
    cryptsvc = @{ Label = 'Cryptographic Services'; Default = 'Automatic' }
    TrustedInstaller = @{ Label = 'Windows Modules Installer'; Default = 'Manual' }
}

$script:UdPolicyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$script:UdPolicyAuKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
$script:UdUxKey = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'

function Get-UdFacts {
    param([int]$Days = 30)
    $errors = @()
    $now = Get-UdNow
    $f = [ordered]@{
        Now = $now; Days = $Days; IsAdmin = $false; Os = $null; Paths = $null
        History = @(); HistoryRead = $false; Failures = @(); Groups = @(); Categories = @{}
        RebootFlags = @(); Drive = $null; Services = @(); SoftwareDistribution = $null
        Policy = $null; Metered = $null; ClockOffset = $null; ImageHealth = $null; SetupHints = $null; SetupLog = $null; Errors = @()
    }
    try { $f.IsAdmin = [bool](Test-UdAdmin) } catch { $errors += 'admin: ' + $_.Exception.Message }
    try { $f.Os = Get-UdOsInfo } catch { $errors += 'os: ' + $_.Exception.Message }
    try { $f.Paths = Get-UdPaths } catch { $errors += 'paths: ' + $_.Exception.Message }

    $events = @()
    try { $f.History = @(Get-UdUpdateHistory); $f.HistoryRead = $true } catch { $errors += 'history: ' + $_.Exception.Message }
    if (-not $f.HistoryRead -or $f.History.Count -eq 0) {
        try { $events = @(Get-UdFailureEvents -Days $Days); $f.HistoryRead = $true } catch { $errors += 'events: ' + $_.Exception.Message }
    }
    $f.Failures = @(ConvertTo-UdFailures -History $f.History -Events $events -Now $now -Days $Days)
    $f.Groups = @(Group-UdFailures -Failures $f.Failures)
    $f.Categories = Get-UdCategories -Failures $f.Failures

    try { $f.RebootFlags = @(Get-UdRebootFlags) } catch { $errors += 'reboot: ' + $_.Exception.Message }
    if ($f.Paths) {
        try { $f.Drive = Get-UdDrive -Drive $f.Paths.SystemDrive } catch { $errors += 'drive: ' + $_.Exception.Message }
        try { $f.SoftwareDistribution = Get-UdFolderInfo -Path $f.Paths.SoftwareDistribution } catch { $errors += 'softwaredistribution: ' + $_.Exception.Message }
    }

    $svc = @()
    foreach ($name in $script:UdServices.Keys) {
        try {
            $svc += [pscustomobject]@{ Name = $name; Label = $script:UdServices[$name].Label; Default = $script:UdServices[$name].Default; StartType = (Get-UdServiceStartType -Name $name) }
        } catch { $errors += ('service {0}: {1}' -f $name, $_.Exception.Message) }
    }
    $f.Services = $svc

    try {
        $p = [ordered]@{}
        foreach ($n in 'WUServer', 'DisableWindowsUpdateAccess', 'DeferFeatureUpdatesPeriodInDays', 'DeferQualityUpdatesPeriodInDays', 'TargetReleaseVersion', 'TargetReleaseVersionInfo', 'ProductVersion') {
            $v = Get-UdRegValue -Path $script:UdPolicyKey -Name $n
            if ($v.Exists) { $p[$n] = $v.Value }
        }
        foreach ($n in 'UseWUServer', 'NoAutoUpdate') {
            $v = Get-UdRegValue -Path $script:UdPolicyAuKey -Name $n
            if ($v.Exists) { $p[$n] = $v.Value }
        }
        $pause = Get-UdRegValue -Path $script:UdUxKey -Name 'PauseUpdatesExpiryTime'
        if ($pause.Exists) { $p['PausedUntil'] = ConvertFrom-UdPauseValue $pause.Value }
        $f.Policy = [pscustomobject]$p
    } catch { $errors += 'policy: ' + $_.Exception.Message }

    try { $f.Metered = Test-UdMetered } catch { $errors += 'metered: ' + $_.Exception.Message }
    try { $f.ClockOffset = Get-UdClockOffsetSeconds } catch { $errors += 'clock: ' + $_.Exception.Message }
    if ($f.IsAdmin) {
        try { $f.ImageHealth = Get-UdImageHealth } catch { $errors += 'dism checkhealth: ' + $_.Exception.Message }
    }

    # Setup logs, only when a big upgrade rolled back.
    if ($f.Paths -and $f.Categories.ContainsKey('Upgrade')) {
        foreach ($l in $script:UdSetupLogs) {
            try {
                $path = $f.Paths.SystemDrive.TrimEnd('\') + '\' + $l.Path
                $lines = @(Get-UdFileTail -Path $path)
                if ($lines.Count) { $f.SetupLog = $path; $f.SetupHints = Get-UdSetupHints -Lines $lines; break }
            } catch { $errors += 'setup log: ' + $_.Exception.Message }
        }
    }
    $f.Errors = $errors
    return [pscustomobject]$f
}
