# Turning the update history and setup logs into findings.

It 'finds KB numbers in update titles' {
    Assert-Equal 'KB5999001' (Get-UdKb $script:UdCu)
    Assert-Equal 'KB2267602' (Get-UdKb $script:UdDefender)
    Assert-Equal '' (Get-UdKb 'Windows 11, version 26H1')
}

It 'a failure counts as resolved only when the same update installed later' {
    $now = [datetime]'2026-12-20T10:00:00'
    $h = @(
        (New-UdHistoryRow 6 $script:UdCu '0x80240034'),
        (New-UdHistoryRow 5 $script:UdCu '' 2),
        (New-UdHistoryRow 4 $script:UdNet '0x800F0831'),
        (New-UdHistoryRow 9 $script:UdNet '' 2)
    )
    $f = @(ConvertTo-UdFailures -History $h -Now $now -Days 30)
    Assert-Equal 2 $f.Count
    Assert-True (@($f | Where-Object { $_.Kb -eq 'KB5999001' })[0].Resolved)
    Assert-True (-not @($f | Where-Object { $_.Kb -eq 'KB5999002' })[0].Resolved) 'an older success does not resolve a newer failure'
    $c = Get-UdCategories -Failures $f
    Assert-True (-not $c.ContainsKey('DownloadMaybe')) 'resolved failures are left out'
    Assert-Equal '0x800F0831' ($c['ComponentStore'] -join ',')
}

It 'ignores failures older than the time window and uninstall rows' {
    $now = [datetime]'2026-12-20T10:00:00'
    $old = New-UdHistoryRow 45 $script:UdCu '0x80242006'
    $un = New-UdHistoryRow 1 $script:UdNet '0x80242006'
    $un.Operation = 2
    Assert-Equal 0 @(ConvertTo-UdFailures -History @($old, $un) -Now $now -Days 30).Count
}

It 'groups repeated failures of one update with every code it failed with' {
    $now = [datetime]'2026-12-20T10:00:00'
    $h = @((New-UdHistoryRow 3 $script:UdCu '0x80242006'), (New-UdHistoryRow 1 $script:UdCu '0x8007000D'), (New-UdHistoryRow 2 $script:UdCu '0x80242006'))
    $g = @(Group-UdFailures -Failures @(ConvertTo-UdFailures -History $h -Now $now -Days 30))
    Assert-Equal 1 $g.Count
    Assert-Equal 3 $g[0].Count
    Assert-Equal '0x8007000D,0x80242006' (@($g[0].Codes | Sort-Object) -join ',')
    Assert-Equal '2026-12-19' $g[0].Last.ToString('yyyy-MM-dd')
}

It 'reads the setup phase and driver names from setup logs' {
    $h = Get-UdSetupHints -Lines @('x 0xC1900101 - 0x20017 y', 'Driver Package: oem42.inf failed', 'Loading Exampledisk.sys failed', 'again oem42.inf')
    Assert-Equal '0x20017' $h.Extend
    Assert-True ($h.Phase -match 'SAFE_OS')
    Assert-Equal 'oem42.inf,exampledisk.sys' (@($h.Drivers) -join ',')
    $none = Get-UdSetupHints -Lines @('nothing here')
    Assert-True ($null -eq $none.Phase)
    Assert-Equal 0 @($none.Drivers).Count
}

It 'reads the pause end date Windows stores' {
    $d = ConvertFrom-UdPauseValue '2027-01-03T08:00:00Z'
    Assert-Equal '2027-01-03' $d.ToUniversalTime().ToString('yyyy-MM-dd')
    Assert-True ($null -eq (ConvertFrom-UdPauseValue ''))
    Assert-True ($null -eq (ConvertFrom-UdPauseValue 'not a date'))
}
