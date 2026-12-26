Register-UdCheck @{
    Id     = 'failed-updates'
    Name   = 'Updates that failed to install'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'Each failure carries an error code. The code says what went wrong, so the repair can match it instead of resetting everything.'
    Test   = {
        param($Facts)
        if (-not $Facts.HistoryRead) { return New-UdResult -Status NotApplicable -Summary 'The update history could not be read.' }
        $open = @($Facts.Groups | Where-Object { -not $_.Resolved })
        $fixed = @($Facts.Groups | Where-Object { $_.Resolved })
        if ($open.Count -eq 0) {
            $s = 'No update has an unresolved failure in the last {0} days.' -f $Facts.Days
            if ($fixed.Count) { $s += (' {0} update(s) failed once and installed later, so they need nothing.' -f $fixed.Count) }
            return New-UdResult -Status Ok -Summary $s
        }
        $details = @()
        foreach ($g in @($open | Select-Object -First 6)) {
            $times = 'once'
            if ($g.Count -gt 1) { $times = '{0} times' -f $g.Count }
            $details += ('{0}: failed {1}, last on {2}.' -f $g.Title, $times, $g.Last.ToString('MMM d'))
            if (@($g.Infos).Count -eq 0) { $details += '  No error code was recorded.' }
            $todo = @()
            foreach ($i in @($g.Infos)) {
                $details += ('  {0} ({1}): {2} {3}' -f $i.Hex, $i.Name, $i.Meaning, $i.Cause).TrimEnd()
                $t = Get-UdCategoryAdvice -Category $i.Category
                if ($i.Category -eq 'Recovery') {
                    if ($g.Title -match 'Recovery Environment|Safe OS|WinRE') { $t = 'This is a Windows Recovery Environment update, so the recovery partition is too small for it. Microsoft''s KB5028997 shows how to make it bigger. Changing partitions can lose data if done wrong, so back up first.' }
                    else { $t = 'Restart and try again. If it keeps failing, C:\Windows\Logs\CBS\CBS.log names the installer that failed.' }
                }
                if ($todo -notcontains $t) { $todo += $t }
            }
            foreach ($t in $todo) { $details += ('  To do: ' + $t) }
        }
        if ($open.Count -gt 6) { $details += ('{0} more failing update(s) are not shown.' -f ($open.Count - 6)) }
        $s = '{0} update(s) keep failing.' -f $open.Count
        if ($fixed.Count) { $s += (' {0} other(s) failed once and installed later.' -f $fixed.Count) }
        return New-UdResult -Status Problem -Summary $s -Details $details
    }
}
