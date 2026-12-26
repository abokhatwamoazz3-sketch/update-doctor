Register-UdCheck @{
    Id       = 'services'
    Name     = 'Turn the update services back on'
    Impact   = 'Big'
    Kind     = 'Change'
    Why      = 'Windows Update needs these services. When one is disabled, updates fail (often with 0x80070422) no matter what else is repaired.'
    Tradeoff = 'If you disabled them on purpose to stop updates, this turns updates back on.'
    Test     = {
        param($Facts)
        $items = @()
        foreach ($s in @($Facts.Services)) {
            if ($s.StartType -eq 'Disabled') { $items += New-UdItem -Key $s.Name -Label $s.Label -Detail ('disabled; normally {0}' -f $s.Default) -Data $s }
        }
        $missing = @($Facts.Services | Where-Object { $null -eq $_.StartType } | ForEach-Object { $_.Label })
        $details = @()
        if ($missing.Count) { $details += ('Not found on this PC: {0}. A repair install of Windows brings missing services back.' -f ($missing -join ', ')) }
        if ($items.Count -eq 0) {
            $s = 'The update services are set the way Windows ships them.'
            if ($Facts.Categories.ContainsKey('Service')) { $details += 'An error code points at a stopped service, but none is disabled. A restart usually starts them again.' }
            return New-UdResult -Status Ok -Summary $s -Details $details
        }
        if ($Facts.Policy -and $null -ne $Facts.Policy.PSObject.Properties['NoAutoUpdate']) { $details += 'A policy also controls updates on this PC (see the policy check). It may switch a service off again.' }
        return New-UdResult -Status Recommended -Summary ('{0} update service(s) are disabled.' -f $items.Count) -Details $details -Items $items
    }
    Apply    = {
        param($Facts, $Selected)
        $undo = @()
        foreach ($i in @($Selected)) {
            Set-UdServiceStartType -Name $i.Data.Name -StartType $i.Data.Default
            $undo += [pscustomobject]@{ Name = $i.Data.Name; Previous = 'Disabled' }
        }
        if ($undo.Count -eq 0) { return $null }
        return [pscustomobject]@{ Services = $undo }
    }
    Undo     = {
        param($UndoData)
        foreach ($s in @($UndoData.Services)) { Set-UdServiceStartType -Name $s.Name -StartType $s.Previous }
    }
}
