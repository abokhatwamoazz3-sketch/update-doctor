# Every check against made-up PCs (tests/Profiles.ps1).

function Get-UdTestResult { param($Facts, [string]$Id); return @(Invoke-UdChecks -Facts $Facts -Only @($Id))[0].Result }
function Get-UdTestEntry { param($Facts, [string]$Id); return @(Invoke-UdChecks -Facts $Facts -Only @($Id))[0] }

It 'every check is complete and has a unique id' {
    Assert-Equal 9 @(Get-UdChecks).Count
    foreach ($c in Get-UdChecks) { Assert-True ($c.Why.Length -gt 40) "$($c.Id) needs a real Why" }
    foreach ($id in 'reset-download-cache', 'component-store') { Assert-True (Get-UdCheck $id).AskFirst "$id must ask first" }
}

It 'a healthy PC has nothing found or recommended' {
    $f = Use-UdProfile 'healthy'
    $bad = @(Invoke-UdChecks -Facts $f | Where-Object { 'Problem', 'Recommended', 'Optional', 'Error' -contains $_.Result.Status })
    Assert-Equal 0 $bad.Count (($bad | ForEach-Object { $_.Check.Id + ': ' + $_.Result.Summary }) -join '; ')
    Assert-Equal 0 @($f.Errors).Count (@($f.Errors) -join '; ')
}

It 'a damaged download recommends the cache reset and nothing heavier' {
    $f = Use-UdProfile 'corrupt-download'
    $r = Get-UdTestResult $f 'failed-updates'
    Assert-Equal 'Problem' $r.Status
    Assert-True (($r.Details -join ' ') -match '0x80242006') ($r.Details -join ' | ')
    Assert-True (($r.Details -join ' ') -match 'failed 2 times')
    Assert-Equal 'Recommended' (Get-UdTestResult $f 'reset-download-cache').Status
    Assert-Equal 'Ok' (Get-UdTestResult $f 'component-store').Status
    Assert-Equal 'Problem' (Get-UdTestResult $f 'pending-reboot').Status
    Assert-Equal 'Ok' (Get-UdTestResult $f 'services').Status
}

It 'the cache reset stops the services, renames both folders and starts them again' {
    $f = Use-UdProfile 'corrupt-download'
    $entry = Invoke-UdApply -Check (Get-UdCheck 'reset-download-cache') -Facts $f
    $calls = @($script:Fake.Calls)
    Assert-Equal 'stop wuauserv' $calls[0]
    Assert-Equal 'stop cryptsvc' $calls[1]
    Assert-True ($calls[2] -match 'SoftwareDistribution -> SoftwareDistribution\.old-20261220-100000$') $calls[2]
    Assert-True ($calls[3] -match 'catroot2 -> catroot2\.old-20261220-100000$') $calls[3]
    Assert-Equal 'start wuauserv' $calls[4]
    Assert-Equal 'start cryptsvc' $calls[5]
    Assert-Equal 'Stopped' $script:Fake.Status['bits'] 'a service that was stopped stays stopped'
    Assert-True $script:Fake.Folders['C:\Windows\SoftwareDistribution.old-20261220-100000']
    Assert-True ((@($entry.Result.Notes) -join ' ') -match 'renamed')
}

It 'the cache reset refuses without administrator rights and changes nothing' {
    $f = Use-UdProfile 'corrupt-download'
    $f.IsAdmin = $false
    $threw = $false
    try { [void](Invoke-UdApply -Check (Get-UdCheck 'reset-download-cache') -Facts $f) } catch { $threw = $true }
    Assert-True $threw
    Assert-Equal 0 $script:Fake.Calls.Count
}

It 'fix -Yes never runs the cache reset or DISM unless named with -Only' {
    $f = Use-UdProfile 'corrupt-download'
    $res = @(Invoke-UdChecks -Facts $f)
    Assert-Equal 0 @(Get-UdAutoSelection -Results $res).Count
    $named = @(Get-UdAutoSelection -Results @(Invoke-UdChecks -Facts $f -Only @('reset-download-cache')) -Only @('reset-download-cache'))
    Assert-Equal 'reset-download-cache' $named[0].Entry.Check.Id
}

It 'a damaged system file store recommends DISM then SFC' {
    $f = Use-UdProfile 'store-damaged'
    $r = Get-UdTestResult $f 'component-store'
    Assert-Equal 'Recommended' $r.Status
    Assert-True ($r.Summary -match '0x800F081F, 0x800F0831') $r.Summary
    Assert-Equal 'NotApplicable' (Get-UdTestResult $f 'reset-download-cache').Status
    $entry = Invoke-UdApply -Check (Get-UdCheck 'component-store') -Facts $f
    Assert-Equal 'dism /Online /Cleanup-Image /RestoreHealth' $script:Fake.Calls[0]
    Assert-Equal 'sfc /scannow' $script:Fake.Calls[1]
    Assert-True $entry.OneWay
}

It 'DISM saying the store cannot be repaired points to a repair install' {
    Reset-UdFake -Options @{ ImageHealth = 'NonRepairable' }
    $r = Get-UdTestResult (Get-UdFacts) 'component-store'
    Assert-Equal 'Problem' $r.Status
    Assert-True (($r.Details -join ' ') -match 'keep personal files')
}

It 'disabled update services are turned back on and undo puts them back exactly' {
    $f = Use-UdProfile 'services-off'
    $e = Get-UdTestEntry $f 'services'
    Assert-Equal 'Recommended' $e.Result.Status
    Assert-Equal 2 @($e.Result.Items).Count
    $j = Invoke-UdApply -Check $e.Check -Facts $f -Selected @($e.Result.Items)
    Assert-Equal 'Manual' $script:Fake.StartTypes['wuauserv']
    Assert-Equal 'Manual' $script:Fake.StartTypes['bits']
    Assert-Equal 'Automatic' $script:Fake.StartTypes['cryptsvc']
    Assert-Equal 1 @(Get-UdOpenJournalEntries).Count
    Invoke-UdUndoEntry -Entry @(Get-UdOpenJournalEntries)[0]
    Assert-Equal 'Disabled' $script:Fake.StartTypes['wuauserv']
    Assert-Equal 'Disabled' $script:Fake.StartTypes['bits']
    Assert-Equal 0 @(Get-UdOpenJournalEntries).Count
    Assert-True ($null -ne $j)
}

It 'fix -Yes turns on only the services and nothing that deletes' {
    $f = Use-UdProfile 'services-off'
    $plan = @(Get-UdAutoSelection -Results @(Invoke-UdChecks -Facts $f))
    Assert-Equal 'services' (@($plan | ForEach-Object { $_.Entry.Check.Id }) -join ',')
}

It 'explains policies and pauses and never offers to change them' {
    $f = Use-UdProfile 'locked-down'
    $r = Get-UdTestResult $f 'policy-blocks'
    Assert-Equal 'Problem' $r.Status
    $t = $r.Details -join ' | '
    Assert-True ($t -match 'wsus\.example\.test') $t
    Assert-True ($t -match 'NoAutoUpdate')
    Assert-True ($t -match 'paused until Jan 3, 2027') $t
    Assert-True ($t -match 'metered')
    Assert-True ($t -match '0x8024002E')
    Assert-Equal 'Advice' (Get-UdCheck 'policy-blocks').Kind
    $p = Get-UdTestResult (Use-UdProfile 'paused') 'policy-blocks'
    Assert-Equal 'Advice' $p.Status
}

It 'an upgrade rollback names the setup phase, the driver and the log' {
    $f = Use-UdProfile 'upgrade-rollback'
    $r = Get-UdTestResult $f 'upgrade-rollback'
    Assert-Equal 'Problem' $r.Status
    $t = $r.Details -join ' | '
    Assert-True ($t -match 'SAFE_OS phase, at the first restart') $t
    Assert-True ($t -match 'oem42\.inf, exampledisk\.sys') $t
    Assert-True ($t -match 'Rollback') $t
    Assert-Equal 'NotApplicable' (Get-UdTestResult (Use-UdProfile 'healthy') 'upgrade-rollback').Status
}

It 'a failure that installed later is reported as needing nothing' {
    $f = Use-UdProfile 'resolved'
    $r = Get-UdTestResult $f 'failed-updates'
    Assert-Equal 'Ok' $r.Status
    Assert-True ($r.Summary -match 'installed later') $r.Summary
    Assert-Equal 'NotApplicable' (Get-UdTestResult $f 'reset-download-cache').Status
}

It 'a full drive and a wrong clock are both found' {
    $f = Use-UdProfile 'full-disk'
    $s = Get-UdTestResult $f 'low-space'
    Assert-Equal 'Problem' $s.Status
    Assert-True ($s.Summary -match '1\.5 GB') $s.Summary
    $c = Get-UdTestResult $f 'clock'
    Assert-Equal 'Problem' $c.Status
    Assert-True ($c.Summary -match '2 hours ahead') $c.Summary
    Assert-True (($c.Details -join ' ') -match 'secure connection')
}

It 'low space between 3 and 11 GB is advice, not a problem' {
    Reset-UdFake -Options @{ Free = [int64]8GB }
    Assert-Equal 'Advice' (Get-UdTestResult (Get-UdFacts) 'low-space').Status
}

It 'the recovery partition error points to Microsoft''s resize article' {
    $f = Use-UdProfile 'winre'
    $r = Get-UdTestResult $f 'failed-updates'
    $t = $r.Details -join ' | '
    Assert-True ($t -match '0x80070643') $t
    Assert-True ($t -match 'KB5028997') $t
    Assert-True ($t -match 'failed 2 times')
}

It 'falls back to the event log when the update history cannot be read' {
    $f = Use-UdProfile 'no-history'
    Assert-True $f.HistoryRead
    Assert-Equal 'Problem' (Get-UdTestResult $f 'failed-updates').Status
    Assert-Equal 'Optional' (Get-UdTestResult $f 'reset-download-cache').Status
}

It 'nothing readable still gives a result for every check, without errors' {
    $f = Use-UdProfile 'nothing-readable'
    Assert-True (-not $f.HistoryRead)
    $res = @(Invoke-UdChecks -Facts $f)
    Assert-Equal 9 $res.Count
    Assert-Equal 0 @($res | Where-Object { $_.Result.Status -eq 'Error' }).Count
    Assert-Equal 'NotApplicable' (Get-UdTestResult $f 'failed-updates').Status
    Assert-Equal 'NotApplicable' (Get-UdTestResult $f 'clock').Status
}

It 'a check that crashes is reported as an error and the others still run' {
    Register-UdCheck @{ Id = 'zz-broken'; Name = 'Broken'; Impact = 'Small'; Kind = 'Advice'; Why = 'x'; Test = { param($Facts) throw 'boom' } }
    try {
        $res = @(Invoke-UdChecks -Facts (Use-UdProfile 'healthy'))
        Assert-Equal 'Error' @($res | Where-Object { $_.Check.Id -eq 'zz-broken' })[0].Result.Status
        Assert-Equal 10 $res.Count
    } finally { $script:UdChecks.Remove('zz-broken') }
}

It '0x80070643 on an update that is not a recovery update does not blame the partition' {
    Reset-UdFake -Options @{ History = @((New-UdHistoryRow 1 $script:UdNet '0x80070643')) }
    $t = (Get-UdTestResult (Get-UdFacts) 'failed-updates').Details -join ' | '
    Assert-True ($t -notmatch 'partition is too small for it') $t
    Assert-True ($t -match 'CBS\.log names the installer') $t
}
