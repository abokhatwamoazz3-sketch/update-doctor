Register-UdCheck @{
    Id     = 'clock'
    Name   = 'PC clock'
    Impact = 'Medium'
    Kind   = 'Advice'
    Why    = 'Secure connections check certificate dates. When the PC clock is minutes or days off, connections to the update servers can fail.'
    Test   = {
        param($Facts)
        $o = $Facts.ClockOffset
        if ($null -eq $o) { return New-UdResult -Status NotApplicable -Summary 'The clock could not be compared with an internet time (no connection?).' }
        $abs = [math]::Abs([double]$o)
        $dir = 'ahead'
        if ($o -lt 0) { $dir = 'behind' }
        if ($abs -ge 300) {
            $amount = '{0} minutes' -f [math]::Round($abs / 60)
            if ($abs -ge 172800) { $amount = '{0} days' -f [math]::Round($abs / 86400) } elseif ($abs -ge 7200) { $amount = '{0} hours' -f [math]::Round($abs / 3600) }
            $details = @('To do: Settings > Time & language > Date & time: turn on "Set time automatically", check the time zone, and press Sync now.')
            if ($Facts.Categories.ContainsKey('SecureConnection')) { $details = @('A failed secure connection (above) fits a wrong clock.') + $details }
            return New-UdResult -Status Problem -Summary ('The PC clock is about {0} {1}.' -f $amount, $dir) -Details $details
        }
        if ($abs -le 1) { return New-UdResult -Status Ok -Summary 'The PC clock is right (within a second).' }
        return New-UdResult -Status Ok -Summary ('The PC clock is right (within {0} seconds).' -f [math]::Round($abs))
    }
}
