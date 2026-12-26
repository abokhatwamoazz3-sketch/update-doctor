# Ui.ps1
# Everything that prints or asks. Kept apart from Core so the engine can be tested.

function Write-UdLine { param([string]$Text = '', [string]$Color = 'Gray'); Write-Host $Text -ForegroundColor $Color }

function Write-UdWrapped {
    param([string]$Text, [string]$Indent = '      ', [string]$Color = 'Gray', [int]$Width = 92)
    $line = $Indent
    foreach ($w in ($Text -split '\s+')) {
        if ($line.Length + $w.Length + 1 -gt $Width -and $line.Trim()) { Write-UdLine $line $Color; $line = $Indent }
        if ($line.Trim()) { $line += ' ' }
        $line += $w
    }
    if ($line.Trim()) { Write-UdLine $line $Color }
}

function Get-UdStatusColor {
    param([string]$Status)
    switch ($Status) { 'Problem' { 'Red' } 'Recommended' { 'Yellow' } 'Optional' { 'Cyan' } 'Advice' { 'Magenta' } 'Ok' { 'Green' } 'Error' { 'Red' } default { 'DarkGray' } }
}

function Show-UdFacts {
    param([Parameter(Mandatory)]$Facts)
    Write-UdLine ''
    Write-UdLine ("update-doctor {0}" -f $script:UdVersion) Cyan
    if ($Facts.Os) { Write-UdLine ("  {0}, build {1}" -f $Facts.Os.Caption, $Facts.Os.Build) }
    $open = @($Facts.Failures | Where-Object { -not $_.Resolved })
    if ($Facts.HistoryRead) {
        if ($open.Count) { Write-UdLine ("  {0} update(s) failing in the last {1} days." -f @($open | Group-Object Key).Count, $Facts.Days) Yellow }
        else { Write-UdLine ("  No unresolved update failures in the last {0} days." -f $Facts.Days) Green }
    } else {
        Write-UdLine '  The update history could not be read.' Yellow
    }
    if (-not $Facts.IsAdmin) { Write-UdLine '  Not running as administrator: repairs need it, and some things cannot be read.' Yellow }
}

function Show-UdScan {
    param([Parameter(Mandatory)][object[]]$Results)
    $n = 0
    $numbered = @()
    foreach ($r in $Results) {
        $s = $r.Result.Status
        if ($s -eq 'NotApplicable') { continue }
        Write-UdLine ''
        $tag = $s.ToUpper()
        if ($s -eq 'Problem') { $tag = 'FOUND' }
        if ($s -eq 'Recommended' -or $s -eq 'Optional') {
            $n++
            $numbered += $r
            Write-UdLine ("{0,2}. [{1}] {2}" -f $n, $tag, $r.Check.Name) (Get-UdStatusColor $s)
        } else {
            Write-UdLine ("    [{0}] {1}" -f $tag, $r.Check.Name) (Get-UdStatusColor $s)
        }
        Write-UdWrapped $r.Result.Summary
        foreach ($d in $r.Result.Details) {
            $c = 'DarkGray'
            if ($d -like 'To do:*') { $c = 'Gray' }
            Write-UdWrapped ('- ' + $d) '      ' $c
        }
        if ($s -eq 'Recommended' -or $s -eq 'Optional') {
            Write-UdWrapped ('Why: ' + $r.Check.Why) '      ' 'DarkGray'
            if ($r.Check.Tradeoff) { Write-UdWrapped ('You give up: ' + $r.Check.Tradeoff) '      ' 'DarkGray' }
            foreach ($i in $r.Result.Items) {
                $mark = ' '
                if ($i.Suggested) { $mark = '*' }
                $extra = ''
                if ($i.Detail) { $extra = '  (' + $i.Detail + ')' }
                Write-UdLine ("        {0} {1}{2}" -f $mark, $i.Label, $extra) DarkGray
            }
        }
    }
    $na = @($Results | Where-Object { $_.Result.Status -eq 'NotApplicable' }).Count
    if ($na) { Write-UdLine ''; Write-UdLine ("    {0} check(s) do not apply to this PC." -f $na) DarkGray }
    return $numbered
}

function ConvertFrom-UdNumberList {
    # "1,3 5-7" -> 1,3,5,6,7
    param([string]$Text, [int]$Max)
    $out = @()
    foreach ($part in ($Text -split '[,\s]+')) {
        if ($part -match '^(\d+)-(\d+)$') { $a = [int]$Matches[1]; $b = [int]$Matches[2]; for ($i = $a; $i -le $b; $i++) { $out += $i } }
        elseif ($part -match '^\d+$') { $out += [int]$part }
    }
    return @($out | Where-Object { $_ -ge 1 -and $_ -le $Max } | Select-Object -Unique)
}

function Get-UdAutoSelection {
    # What "fix -Yes" applies: Recommended changes (plus Optional with
    # -IncludeOptional), each with its suggested items.
    param([Parameter(Mandatory)][object[]]$Results, [switch]$IncludeOptional, [string[]]$Only)
    $out = @()
    foreach ($r in $Results) {
        if ($r.Check.Kind -eq 'Advice') { continue }
        if ($r.Check.AskFirst -and -not ($Only -and $Only -contains $r.Check.Id)) { continue }
        $ok = $r.Result.Status -eq 'Recommended' -or ($IncludeOptional -and $r.Result.Status -eq 'Optional')
        if (-not $ok) { continue }
        $items = @($r.Result.Items | Where-Object { $_.Suggested })
        if ($r.Result.Items.Count -gt 0 -and $items.Count -eq 0) { continue }
        $out += [pscustomobject]@{ Entry = $r; Items = $items }
    }
    return $out
}

function Read-UdItemChoice {
    param([Parameter(Mandatory)]$Entry)
    $items = @($Entry.Result.Items)
    if ($items.Count -eq 0) { return @() }
    Write-UdLine ("  {0}:" -f $Entry.Check.Name) Cyan
    for ($i = 0; $i -lt $items.Count; $i++) {
        $mark = ' '
        if ($items[$i].Suggested) { $mark = '*' }
        $extra = ''
        if ($items[$i].Detail) { $extra = '  (' + $items[$i].Detail + ')' }
        Write-UdLine ("    {0,2}. {1} {2}{3}" -f ($i + 1), $mark, $items[$i].Label, $extra)
    }
    $a = Read-Host '  Which ones? Enter for the ones marked *, numbers like 1,3, A for all, N for none'
    if (-not $a.Trim()) { return @($items | Where-Object { $_.Suggested }) }
    if ($a -match '^\s*[aA]') { return $items }
    if ($a -match '^\s*[nN]') { return @() }
    return @(ConvertFrom-UdNumberList -Text $a -Max $items.Count | ForEach-Object { $items[$_ - 1] })
}

function Invoke-UdApplyPlan {
    param([Parameter(Mandatory)]$Facts, [Parameter(Mandatory)][object[]]$Plan)
    $applied = 0
    foreach ($p in $Plan) {
        $c = $p.Entry.Check
        if ($p.Entry.Result.Items.Count -gt 0 -and @($p.Items).Count -eq 0) { continue }
        if ($c.Duration) { Write-UdLine ("  running {0} ({1})..." -f $c.Name, $c.Duration) DarkGray }
        try {
            $entry = Invoke-UdApply -Check $c -Facts $Facts -Selected @($p.Items)
            if ($entry) {
                $applied++
                Write-UdLine ("  done   {0}" -f $c.Name) Green
                if ($entry.OneWay -and $entry.Result -and $entry.Result.Notes) { foreach ($n in @($entry.Result.Notes)) { Write-UdWrapped $n '         ' 'DarkGray' } }
            }
            else { Write-UdLine ("  skip   {0} (nothing to change)" -f $c.Name) DarkGray }
        } catch {
            Write-UdLine ("  failed {0}: {1}" -f $c.Name, $_.Exception.Message) Red
        }
    }
    Write-UdLine ''
    if ($applied -gt 0) {
        Write-UdLine 'Restart the PC, then try Windows Update again (Settings > Windows Update > Check for updates).' Cyan
        Write-UdLine 'Service start types can be put back with: undo' DarkGray
    }
    return $applied
}

function Invoke-UdFixCommand {
    param([Parameter(Mandatory)]$Facts, [switch]$Yes, [switch]$IncludeOptional, [string[]]$Only)
    $results = @(Invoke-UdChecks -Facts $Facts -Only $Only)
    if ($Yes) {
        $plan = @(Get-UdAutoSelection -Results $results -IncludeOptional:$IncludeOptional -Only $Only)
        if ($plan.Count -eq 0) { Write-UdLine 'Nothing recommended to change.' Green; return 0 }
        return Invoke-UdApplyPlan -Facts $Facts -Plan $plan
    }
    Show-UdFacts $Facts
    $numbered = @(Show-UdScan -Results $results)
    $changeable = @($numbered | Where-Object { $_.Check.Kind -ne 'Advice' })
    if ($changeable.Count -eq 0) { Write-UdLine ''; Write-UdLine 'Nothing here needs a repair from this tool. Any advice above is for you to follow.' Green; return 0 }
    Write-UdLine ''
    $a = Read-Host 'Which fixes? R = all Recommended, A = all, numbers like 1,3, Enter = none'
    $chosen = @()
    if ($a -match '^\s*[rR]') { $chosen = @($numbered | Where-Object { $_.Result.Status -eq 'Recommended' }) }
    elseif ($a -match '^\s*[aA]') { $chosen = $numbered }
    elseif ($a.Trim()) { $chosen = @(ConvertFrom-UdNumberList -Text $a -Max $numbered.Count | ForEach-Object { $numbered[$_ - 1] }) }
    $chosen = @($chosen | Where-Object { $_.Check.Kind -ne 'Advice' })
    if ($chosen.Count -eq 0) { Write-UdLine 'Nothing changed.'; return 0 }
    $plan = @()
    foreach ($c in $chosen) {
        $items = @()
        if ($c.Result.Items.Count -gt 0) { $items = @(Read-UdItemChoice -Entry $c) }
        $plan += [pscustomobject]@{ Entry = $c; Items = $items }
    }
    return Invoke-UdApplyPlan -Facts $Facts -Plan $plan
}

function Invoke-UdUndoCommand {
    param([switch]$All, [switch]$Yes)
    $open = @(Get-UdOpenJournalEntries)
    if ($open.Count -eq 0) { Write-UdLine 'There is nothing to undo.' Green; return 0 }
    $pick = $open
    if (-not $All) {
        for ($i = 0; $i -lt $open.Count; $i++) {
            Write-UdLine ("  {0,2}. {1}  ({2})" -f ($i + 1), $open[$i].Label, ((ConvertFrom-UdJournalTime $open[$i].Time).ToString('yyyy-MM-dd HH:mm')))
        }
        $a = Read-Host 'Undo which? A = all, numbers like 1,2, Enter = none'
        if ($a -match '^\s*[aA]') { $pick = $open }
        elseif ($a.Trim()) { $pick = @(ConvertFrom-UdNumberList -Text $a -Max $open.Count | ForEach-Object { $open[$_ - 1] }) }
        else { return 0 }
    }
    $n = 0
    foreach ($e in $pick) {
        try { Invoke-UdUndoEntry -Entry $e; $n++; Write-UdLine ("  undone {0}" -f $e.Label) Green }
        catch { Write-UdLine ("  failed {0}: {1}" -f $e.Label, $_.Exception.Message) Red }
    }
    return $n
}

function Show-UdHistory {
    $entries = @(Read-UdJournal | Sort-Object Time)
    Write-UdLine ''
    Write-UdLine 'Changes made by update-doctor' Cyan
    if ($entries.Count -eq 0) { Write-UdLine '  None yet.' DarkGray }
    foreach ($e in $entries) {
        $state = 'active'
        if ($e.Undone) { $state = 'undone' }
        Write-UdLine ('  {0}  {1}  ({2})' -f (ConvertFrom-UdJournalTime $e.Time).ToString('yyyy-MM-dd HH:mm'), $e.Label, $state)
    }
}

function Show-UdExplain {
    param([Parameter(Mandatory)][string]$Code)
    $info = Get-UdCodeInfo -Code $Code
    Write-UdLine ''
    if (-not $info) { Write-UdLine ("'{0}' is not an error code this tool can read. Codes look like 0x80070002." -f $Code) Yellow; return }
    Write-UdLine ("{0}  {1}" -f $info.Hex, $info.Name) Cyan
    Write-UdWrapped $info.Meaning '  '
    if ($info.Cause) { Write-UdWrapped ('Usual cause: ' + $info.Cause) '  ' 'DarkGray' }
    $fix = Get-UdCategoryAdvice -Category $info.Category
    if ($fix) { Write-UdWrapped ('What helps: ' + $fix) '  ' }
    if (-not $info.Known) { Write-UdWrapped 'This exact code is not in the table, so the meaning above comes from the kind of code it is. Searching Microsoft Learn for the code gives more.' '  ' 'DarkGray' }
    if ($info.Source) { Write-UdWrapped ('Source: ' + $info.Source) '  ' 'DarkGray' }
}

