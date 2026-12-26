# Space figures from Microsoft, "Free up space for Windows updates":
# quality (monthly) updates need 2-3 GB or more, feature updates 6-11 GB or more.
Register-UdCheck @{
    Id     = 'low-space'
    Name   = 'Free space for updates'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'Microsoft says monthly updates need 2-3 GB or more of free space, and the big yearly feature updates 6-11 GB or more.'
    Test   = {
        param($Facts)
        if (-not $Facts.Drive) { return New-UdResult -Status NotApplicable -Summary 'The free space could not be read.' }
        $free = $Facts.Drive.Free
        $text = Format-UdSize $free
        $spaceCodes = $Facts.Categories.ContainsKey('Space')
        $tip = 'To do: free up space (Settings > System > Storage, or the space-why tool), then try again.'
        if ($free -lt 3GB) { return New-UdResult -Status Problem -Summary ('Only {0} is free on the system drive. Monthly updates need 2-3 GB or more.' -f $text) -Details @($tip) }
        if ($spaceCodes -and $free -lt 20GB) { return New-UdResult -Status Problem -Summary ('{0} is free, and an update failed for lack of space. Big feature updates can need 20 GB on some PCs.' -f $text) -Details @($tip) }
        if ($free -lt 11GB) { return New-UdResult -Status Advice -Summary ('{0} is free: enough for monthly updates, maybe not for the yearly feature update (6-11 GB or more).' -f $text) -Details @($tip) }
        return New-UdResult -Status Ok -Summary ('{0} is free on the system drive.' -f $text)
    }
}
