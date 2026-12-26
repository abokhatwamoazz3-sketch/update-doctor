# Analysis.ps1
# Pure functions: turning raw update history and logs into findings. No Windows calls.

function Get-UdKb {
    param([string]$Title)
    $m = [regex]::Match([string]$Title, 'KB\d{6,8}')
    if ($m.Success) { return $m.Value }
    return ''
}

function ConvertTo-UdFailures {
    # Failed installs in the last $Days days. A failure counts as resolved when
    # the same update (same KB, or same title) installed later.
    param([object[]]$History = @(), [object[]]$Events = @(), [datetime]$Now, [int]$Days = 30)
    $since = $Now.AddDays(-$Days)
    $rows = @()
    if (@($History).Count) {
        foreach ($h in @($History)) {
            if ($h.Operation -ne 1) { continue }
            $kb = Get-UdKb $h.Title
            $key = $kb
            if (-not $key) { $key = [string]$h.Title }
            $rows += [pscustomobject]@{ Date = [datetime]$h.Date; Title = [string]$h.Title; Kb = $kb; Key = $key; Failed = ($h.ResultCode -eq 4 -or $h.ResultCode -eq 5); Code = $h.HResult }
        }
    } else {
        foreach ($e in @($Events)) {
            $kb = Get-UdKb $e.Title
            $key = $kb
            if (-not $key) { $key = [string]$e.Title }
            $rows += [pscustomobject]@{ Date = [datetime]$e.Date; Title = [string]$e.Title; Kb = $kb; Key = $key; Failed = $true; Code = $e.Code }
        }
    }
    $out = @()
    foreach ($r in @($rows | Where-Object { $_.Failed -and $_.Date -ge $since } | Sort-Object Date)) {
        $later = @($rows | Where-Object { -not $_.Failed -and $_.Key -eq $r.Key -and $_.Date -gt $r.Date })
        $info = $null
        if ($null -ne $r.Code -and [string]$r.Code -ne '' -and [string]$r.Code -ne '0') { $info = Get-UdCodeInfo -Code $r.Code }
        $out += [pscustomobject]@{ Date = $r.Date; Title = $r.Title; Kb = $r.Kb; Key = $r.Key; Info = $info; Resolved = ($later.Count -gt 0) }
    }
    return $out
}

function Group-UdFailures {
    # One row per failing update, newest first, with every code it failed with.
    param([object[]]$Failures)
    $groups = @()
    foreach ($g in @($Failures | Group-Object Key)) {
        $items = @($g.Group | Sort-Object Date)
        $codes = @($items | Where-Object { $_.Info } | ForEach-Object { $_.Info.Hex } | Select-Object -Unique)
        $infos = @($items | Where-Object { $_.Info } | Sort-Object { $_.Info.Hex } -Unique | ForEach-Object { $_.Info })
        $groups += [pscustomobject]@{ Key = $g.Name; Title = $items[-1].Title; Kb = $items[-1].Kb; Count = $items.Count; First = $items[0].Date; Last = $items[-1].Date; Codes = $codes; Infos = $infos; Resolved = ($items[-1].Resolved) }
    }
    return @($groups | Sort-Object @{ Expression = 'Last'; Descending = $true }, Key)
}

function Get-UdCategories {
    # Category -> list of codes seen, for unresolved failures only.
    param([object[]]$Failures)
    $cats = @{}
    foreach ($f in @($Failures | Where-Object { -not $_.Resolved -and $_.Info })) {
        $c = $f.Info.Category
        if (-not $cats.ContainsKey($c)) { $cats[$c] = @() }
        if ($cats[$c] -notcontains $f.Info.Hex) { $cats[$c] += $f.Info.Hex }
    }
    # Same order on every PowerShell version and locale.
    foreach ($k in @($cats.Keys)) { $cats[$k] = @([string[]]$cats[$k] | Sort-Object { [Convert]::ToUInt32(($_ -replace '^0x', ''), 16) }) }
    return $cats
}

function Get-UdSetupHints {
    # Reads setuperr.log / setupact.log lines for the 0xC1900101 extend code and
    # for driver files (oemNN.inf, name.sys) that setup names.
    param([string[]]$Lines)
    $phase = $null; $extend = $null
    $drivers = @()
    foreach ($l in @($Lines)) {
        $m = [regex]::Match([string]$l, '0x[Cc]1900101\s*-\s*0x([0-9A-Fa-f]{5})\b')
        if ($m.Success) { $extend = '0x' + $m.Groups[1].Value.ToUpper(); $phase = [int]::Parse($m.Groups[1].Value.Substring(0, 1)) }
        foreach ($d in [regex]::Matches([string]$l, '\b(oem\d+\.inf|[A-Za-z0-9_\-]+\.sys)\b')) {
            $name = $d.Groups[1].Value.ToLower()
            if ($drivers -notcontains $name) { $drivers += $name }
        }
    }
    $phaseText = $null
    if ($null -ne $phase -and $script:UdSetupPhases.ContainsKey($phase)) { $phaseText = $script:UdSetupPhases[$phase] }
    return [pscustomobject]@{ Extend = $extend; Phase = $phaseText; Drivers = @($drivers | Select-Object -First 5) }
}

function ConvertFrom-UdPauseValue {
    # Windows stores the pause end as text like 2026-12-31T08:00:00Z.
    param($Value)
    if ($null -eq $Value -or [string]$Value -eq '') { return $null }
    if ($Value -is [datetime]) { return $Value }
    $d = [datetime]::MinValue
    if ([datetime]::TryParse([string]$Value, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { return $d.ToLocalTime() }
    return $null
}

function Format-UdSize {
    param([int64]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N1} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} KB' -f ($Bytes / 1KB))
}
