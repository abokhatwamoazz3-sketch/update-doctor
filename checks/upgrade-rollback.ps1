# 0xC1900101: Microsoft says a rollback, most often caused by a driver. The
# extend code's first digit is the setup phase; setup logs name the driver.
# Sources: learn.microsoft.com/windows/deployment/upgrade/upgrade-error-codes and .../log-files
Register-UdCheck @{
    Id     = 'upgrade-rollback'
    Name   = 'Big Windows upgrade rolled back'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'When a version upgrade (for example to a new Windows 11 version) rolls back with 0xC1900101, a driver is the most common cause. The setup log usually names it.'
    Test   = {
        param($Facts)
        if (-not $Facts.Categories.ContainsKey('Upgrade')) { return New-UdResult -Status NotApplicable -Summary 'No upgrade rolled back.' }
        $details = @()
        $h = $Facts.SetupHints
        if ($h -and $h.Phase) { $details += ('Setup failed in {0} (extend code {1}).' -f $h.Phase, $h.Extend) }
        if ($h -and @($h.Drivers).Count) {
            $details += ('The setup log names these driver files: {0}.' -f (@($h.Drivers) -join ', '))
            $details += 'To do: update that driver from the PC or device maker (or uninstall the device in Device Manager for the upgrade), then try again.'
        } else {
            $details += 'To do: update drivers (graphics, storage, Wi-Fi) from the PC maker, unplug devices you do not need, then try again.'
        }
        if ($Facts.SetupLog) { $details += ('Log: {0}' -f $Facts.SetupLog) }
        else { $details += 'Logs: C:\$Windows.~BT\Sources\Rollback\setuperr.log (rollback) or C:\Windows\Panther\setuperr.log (hidden folders).' }
        return New-UdResult -Status Problem -Summary 'A Windows version upgrade rolled back (0xC1900101).' -Details $details
    }
}
