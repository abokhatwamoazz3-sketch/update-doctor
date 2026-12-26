# Reads Windows Update policy and pause settings and explains them. It never
# changes them: they are often set on purpose, by you or by an organization.
Register-UdCheck @{
    Id     = 'policy-blocks'
    Name   = 'Settings and policies that hold updates back'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'A paused update, a company update server or a policy can stop updates without any error on screen. This only explains them and changes nothing.'
    Test   = {
        param($Facts)
        $p = $Facts.Policy
        $blocks = @()
        $notes = @()
        if ($p) {
            $has = { param($n) $null -ne $p.PSObject.Properties[$n] }
            if ((& $has 'DisableWindowsUpdateAccess') -and [int]$p.DisableWindowsUpdateAccess -eq 1) { $blocks += 'A policy turns off access to Windows Update (DisableWindowsUpdateAccess).' }
            if ((& $has 'NoAutoUpdate') -and [int]$p.NoAutoUpdate -eq 1) { $blocks += 'A policy turns off automatic updates (NoAutoUpdate).' }
            if ((& $has 'UseWUServer') -and [int]$p.UseWUServer -eq 1) {
                $srv = 'a company update server'
                if ((& $has 'WUServer') -and $p.WUServer) { $srv = 'the company update server {0}' -f $p.WUServer }
                $blocks += ('Updates come from {0} (WSUS), not from Microsoft. If this PC is no longer managed, an old policy may be left behind.' -f $srv)
            }
            if ((& $has 'PausedUntil') -and $p.PausedUntil -and $p.PausedUntil -gt $Facts.Now) { $notes += ('Updates are paused until {0}. Settings > Windows Update > Resume updates ends the pause.' -f $p.PausedUntil.ToString('MMM d, yyyy')) }
            if ((& $has 'DeferFeatureUpdatesPeriodInDays') -and [int]$p.DeferFeatureUpdatesPeriodInDays -gt 0) { $notes += ('Feature updates are held back {0} days by policy.' -f $p.DeferFeatureUpdatesPeriodInDays) }
            if ((& $has 'DeferQualityUpdatesPeriodInDays') -and [int]$p.DeferQualityUpdatesPeriodInDays -gt 0) { $notes += ('Monthly updates are held back {0} days by policy.' -f $p.DeferQualityUpdatesPeriodInDays) }
            if ((& $has 'TargetReleaseVersion') -and [int]$p.TargetReleaseVersion -eq 1) {
                $v = ''
                if ((& $has 'TargetReleaseVersionInfo') -and $p.TargetReleaseVersionInfo) { $v = ' ' + $p.TargetReleaseVersionInfo }
                $notes += ('A policy keeps Windows on version{0}, so newer versions are not offered.' -f $v)
            }
        }
        if ($Facts.Metered -eq $true) { $notes += 'This connection is set as metered, so Windows may wait to download updates. Settings > Network & internet > (your connection) > Metered connection.' }
        if ($Facts.Categories.ContainsKey('Policy')) { $blocks = @(('Error code(s) {0} come from such a policy.' -f ($Facts.Categories['Policy'] -join ', '))) + $blocks }
        if ($blocks.Count) {
            $all = $blocks + $notes + @('To do: on a work or school PC, ask IT. On your own PC, the policy was set by a tool or by hand under HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate.')
            return New-UdResult -Status Problem -Summary 'A policy controls Windows Update on this PC.' -Details $all
        }
        if ($notes.Count) { return New-UdResult -Status Advice -Summary 'Updates are held back on purpose.' -Details $notes }
        return New-UdResult -Status Ok -Summary 'No pause, policy or metered connection holds updates back.'
    }
}
