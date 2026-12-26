# Microsoft's mitigation for 0x80242006: rename SoftwareDistribution\DataStore,
# SoftwareDistribution\Download and System32\catroot2, then download again.
# This renames the whole SoftwareDistribution folder (it holds both) and
# catroot2, so nothing is deleted and the old copies can be put back by hand.
Register-UdCheck @{
    Id       = 'reset-download-cache'
    Name     = 'Reset the update download cache'
    Impact   = 'Big'
    Kind     = 'OneWay'
    AskFirst = $true
    Duration = 'about a minute'
    Why      = 'Your error codes point at a damaged download. Windows downloads updates again into a fresh, empty cache.'
    Tradeoff = 'The Update history list in Settings starts empty (the updates stay installed). The old folders are renamed, not deleted.'
    Test     = {
        param($Facts)
        $c = $Facts.Categories
        $sd = $Facts.SoftwareDistribution
        $size = ''
        if ($sd -and $sd.Exists) { $size = ' The cache now holds {0}.' -f (Format-UdSize $sd.Size) }
        $details = @()
        if (@($Facts.RebootFlags).Count) { $details += 'Restart first: Windows is waiting for one, and it is the smaller step. Reset the cache if the update still fails after the restart.' }
        if ($c.ContainsKey('Download')) {
            return New-UdResult -Status Recommended -Summary ('Error code(s) {0} mean a downloaded update is damaged.{1}' -f ($c['Download'] -join ', '), $size) -Details $details
        }
        if ($c.ContainsKey('DownloadMaybe')) {
            return New-UdResult -Status Optional -Summary ('Error code(s) {0} can come from a damaged download. Try this if the same update keeps failing.{1}' -f ($c['DownloadMaybe'] -join ', '), $size) -Details $details
        }
        return New-UdResult -Status NotApplicable -Summary 'No error code points at the download cache.'
    }
    Apply    = {
        param($Facts, $Selected)
        if (-not $Facts.IsAdmin) { throw 'This needs administrator rights.' }
        $p = $Facts.Paths
        $stamp = (Get-UdNow).ToString('yyyyMMdd-HHmmss')
        $names = 'wuauserv', 'bits', 'cryptsvc'
        $wasRunning = @($names | Where-Object { (Get-UdServiceStatus -Name $_) -eq 'Running' })
        foreach ($n in $names) { if ((Get-UdServiceStatus -Name $n) -eq 'Running') { Stop-UdService -Name $n } }
        $notes = @()
        try {
            foreach ($path in $p.SoftwareDistribution, $p.Catroot2) {
                if (-not (Test-UdPath -Path $path)) { continue }
                $leaf = @($path -split '[\\/]' | Where-Object { $_ })[-1]
                $new = '{0}.old-{1}' -f $leaf, $stamp
                Rename-UdFolder -Path $path -NewName $new
                $notes += ('{0} was renamed to {1}. Delete it once updates work again.' -f $path, $new)
            }
        } finally {
            foreach ($n in $wasRunning) { try { Start-UdService -Name $n } catch { $notes += ('Could not start {0} again: {1}. A restart starts it.' -f $n, $_.Exception.Message) } }
        }
        $notes += 'Windows makes fresh folders by itself the next time it checks for updates.'
        return [pscustomobject]@{ Notes = $notes }
    }
}
