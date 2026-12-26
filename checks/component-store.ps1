# Microsoft's mitigation for component store errors (0x800F081F, 0x800F0831,
# 0x80073701 and others): Dism.exe /Online /Cleanup-Image /RestoreHealth, then
# Sfc.exe /Scannow, then restart.
Register-UdCheck @{
    Id       = 'component-store'
    Name     = 'Repair Windows system files (DISM and SFC)'
    Impact   = 'Big'
    Kind     = 'OneWay'
    AskFirst = $true
    Duration = '15 to 45 minutes; keep the PC on and online'
    Why      = 'Windows keeps a store of its own system files and installs updates into it. When that store is damaged, updates fail until it is repaired.'
    Tradeoff = 'It takes a while and downloads good copies of damaged files from Windows Update.'
    Test     = {
        param($Facts)
        $c = $Facts.Categories
        $h = $Facts.ImageHealth
        if ($h -eq 'NonRepairable') {
            return New-UdResult -Status Problem -Summary 'DISM says the system file store cannot be repaired in place.' -Details @('To do: a repair install keeps your files and apps: run Windows setup from Microsoft''s "Download Windows" page and choose to keep personal files and apps.')
        }
        if ($c.ContainsKey('ComponentStore')) {
            return New-UdResult -Status Recommended -Summary ('Error code(s) {0} mean the system file store is damaged.' -f ($c['ComponentStore'] -join ', '))
        }
        if ($h -eq 'Repairable') {
            return New-UdResult -Status Recommended -Summary 'DISM''s quick check says the system file store is damaged and can be repaired.'
        }
        if ($h -eq 'Healthy') { return New-UdResult -Status Ok -Summary 'DISM''s quick check found the system file store healthy.' }
        return New-UdResult -Status NotApplicable -Summary 'No error code points at system files, and the quick check needs administrator rights.'
    }
    Apply    = {
        param($Facts, $Selected)
        if (-not $Facts.IsAdmin) { throw 'This needs administrator rights.' }
        $notes = @()
        $d = Invoke-UdDism -Arguments @('/Online', '/Cleanup-Image', '/RestoreHealth')
        if ($d -eq 0) { $notes += 'DISM repaired the system file store (or found nothing to repair).' }
        else { $notes += ('DISM ended with code {0}. Check the internet connection; the log is C:\Windows\Logs\DISM\dism.log.' -f $d) }
        $s = Invoke-UdSfc
        if ($s -eq 0) { $notes += 'SFC finished without problems.' }
        else { $notes += ('SFC ended with code {0}; it lists what it fixed or could not fix above.' -f $s) }
        return [pscustomobject]@{ Notes = $notes; Dism = $d; Sfc = $s }
    }
}
