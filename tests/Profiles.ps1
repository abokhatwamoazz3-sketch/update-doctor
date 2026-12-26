# Profiles.ps1
# Made-up PCs for the tests. KB numbers, servers and dates are invented.

function ConvertTo-UdSigned {
    # Windows Update reports HRESULTs as signed numbers; the tests do the same.
    param([string]$Hex)
    $n = [int64][Convert]::ToUInt32($Hex.Substring(2), 16)
    if ($n -gt 2147483647) { $n -= 4294967296 }
    return $n
}

function New-UdHistoryRow {
    param([int]$DaysAgo, [string]$Title, [string]$Code = '', [int]$Result = 4)
    $h = [int64]0
    if ($Code) { $h = ConvertTo-UdSigned $Code }
    return [pscustomobject]@{ Date = ([datetime]'2026-12-20T10:00:00').AddDays(-$DaysAgo); Title = $Title; HResult = $h; ResultCode = $Result; Operation = 1 }
}

$script:UdCu = '2026-12 Cumulative Update for Windows 11 Version 25H2 for x64-based Systems (KB5999001)'
$script:UdNet = '2026-12 Cumulative Update for .NET Framework 3.5 and 4.8.1 (KB5999002)'
$script:UdDefender = 'Security Intelligence Update for Microsoft Defender Antivirus - KB2267602 (Version 1.999.1.0)'
$script:UdFeature = 'Windows 11, version 26H1'
$script:UdWinRe = '2026-12 Windows Recovery Environment Update for Windows 11 (KB5999441)'

function Use-UdProfile {
    param([Parameter(Mandatory)][string]$Name)
    $ok = @(
        (New-UdHistoryRow 12 $script:UdDefender '' 2),
        (New-UdHistoryRow 30 '2026-11 Cumulative Update for Windows 11 Version 25H2 for x64-based Systems (KB5998001)' '' 2)
    )
    $o = @{ History = $ok }
    switch ($Name) {
        'healthy' { }
        'corrupt-download' {
            $o.History = $ok + @((New-UdHistoryRow 3 $script:UdCu '0x80242006'), (New-UdHistoryRow 1 $script:UdCu '0x8007000D'))
            $o.RebootFlags = @('WindowsUpdate')
        }
        'store-damaged' {
            $o.History = $ok + @((New-UdHistoryRow 2 $script:UdCu '0x800F081F'), (New-UdHistoryRow 2 $script:UdNet '0x800F0831'))
            $o.ImageHealth = 'Repairable'
        }
        'services-off' {
            $o.History = $ok + @((New-UdHistoryRow 1 $script:UdCu '0x80070422'))
            $o.StartTypes = @{ wuauserv = 'Disabled'; bits = 'Disabled'; cryptsvc = 'Automatic'; TrustedInstaller = 'Manual' }
            $o.Status = @{ wuauserv = 'Stopped'; bits = 'Stopped'; cryptsvc = 'Running'; TrustedInstaller = 'Stopped' }
        }
        'locked-down' {
            $o.History = $ok + @((New-UdHistoryRow 1 $script:UdCu '0x8024002E'))
            $o.Registry = @{
                'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate|WUServer' = 'http://wsus.example.test:8530'
                'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU|UseWUServer' = 1
                'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU|NoAutoUpdate' = 1
                'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings|PauseUpdatesExpiryTime' = '2027-01-03T08:00:00Z'
            }
            $o.Metered = $true
        }
        'paused' {
            $o.Registry = @{ 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings|PauseUpdatesExpiryTime' = '2027-01-03T08:00:00Z' }
        }
        'upgrade-rollback' {
            $o.History = $ok + @((New-UdHistoryRow 4 $script:UdFeature '0xC1900101'))
            $o.SetupLog = @(
                '2026-12-16 21:04:11, Error                 SP     Operation failed: Add [1] Driver Package: oem42.inf. Error: 0x80070002',
                '2026-12-16 21:04:12, Error                 MOUPG  CSetupManager::Execute: 0xC1900101 - 0x20017',
                '2026-12-16 21:04:12, Error                 SP     Loading exampledisk.sys failed'
            )
        }
        'resolved' {
            $o.History = $ok + @((New-UdHistoryRow 6 $script:UdCu '0x80240034'), (New-UdHistoryRow 5 $script:UdCu '' 2))
        }
        'full-disk' {
            $o.History = $ok + @((New-UdHistoryRow 1 $script:UdCu '0x80070070'), (New-UdHistoryRow 1 $script:UdNet '0x80072F8F'))
            $o.Free = [int64]1536MB
            $o.ClockOffset = 7400
        }
        'winre' {
            $o.History = $ok + @((New-UdHistoryRow 8 $script:UdWinRe '0x80070643'), (New-UdHistoryRow 1 $script:UdWinRe '0x80070643'))
        }
        'no-history' {
            $o.HistoryThrows = $true
            $o.Events = @([pscustomobject]@{ Date = ([datetime]'2026-12-19T09:00:00'); Title = $script:UdCu; Code = '0x80240034' })
        }
        'nothing-readable' {
            $o.HistoryThrows = $true; $o.EventsThrow = $true; $o.ClockOffset = $null; $o.ImageHealth = $null; $o.Admin = $false
        }
        default { throw "Unknown profile $Name" }
    }
    Reset-UdFake -Options $o
    return (Get-UdFacts)
}
