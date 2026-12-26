Register-UdCheck @{
    Id     = 'pending-reboot'
    Name   = 'Waiting for a restart'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'Windows finishes many updates during a restart. Until then, new updates can fail or refuse to start.'
    Test   = {
        param($Facts)
        $flags = @($Facts.RebootFlags)
        if ($flags.Count -eq 0) { return New-UdResult -Status Ok -Summary 'Windows is not waiting for a restart.' }
        $names = @{ ComponentServicing = 'an installed update'; WindowsUpdate = 'Windows Update'; FileRename = 'files that are replaced at restart' }
        $what = @($flags | ForEach-Object { $names[$_] }) -join ', '
        $details = @('To do: restart the PC (use Restart, not Shut down: with Fast Startup on, Shut down does not fully restart Windows), then check for updates again.')
        if ($Facts.Categories.ContainsKey('Restart')) { $details = @('The error codes above ask for this restart too.') + $details }
        return New-UdResult -Status Problem -Summary ('Windows is waiting for a restart ({0}).' -f $what) -Details $details
    }
}
