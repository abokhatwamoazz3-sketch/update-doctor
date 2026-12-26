# The error code table and the code reader.

It 'every code in the table is complete and points at a known category and source' {
    $cats = @($script:UdCategoryAdvice.Keys)
    foreach ($k in $script:UdCodes.Keys) {
        $v = $script:UdCodes[$k]
        Assert-True ($k -cmatch '^0x[0-9A-F]{8}$') "$k must be written as 0x and 8 upper-case hex digits"
        Assert-True ($v.Name -and $v.Meaning -and $v.Cause) "$k needs a name, a meaning and a cause"
        Assert-True ($cats -contains $v.Category) "$k has unknown category $($v.Category)"
        Assert-True ($script:UdSourceText.ContainsKey($v.Source)) "$k has unknown source $($v.Source)"
    }
    Assert-True ($script:UdCodes.Count -ge 50) ('Only {0} codes' -f $script:UdCodes.Count)
}

It 'reads codes written as hex, as signed numbers and as unsigned numbers' {
    Assert-Equal '0x80070002' (Get-UdCodeInfo '0x80070002').Hex
    Assert-Equal '0x80070002' (Get-UdCodeInfo '80070002').Hex
    Assert-Equal '0x80240034' (Get-UdCodeInfo '-2145124300').Hex
    Assert-Equal '0x80240034' (Get-UdCodeInfo ([int64]-2145124300)).Hex
    Assert-Equal '0x80240034' (Get-UdCodeInfo ([int64]2149842996)).Hex
    Assert-Equal '0x80073712' (Get-UdCodeInfo 0x80073712).Hex 'a hex literal is negative in PowerShell'
    Assert-Equal '0xC1900101' (Get-UdCodeInfo '0xc1900101').Hex
    Assert-True ($null -eq (Get-UdCodeInfo 'hello'))
    Assert-True ($null -eq (Get-UdCodeInfo '0x8007'))
}

It 'explains known codes with the right category' {
    Assert-Equal 'Download' (Get-UdCodeInfo '0x80242006').Category
    Assert-Equal 'ComponentStore' (Get-UdCodeInfo '0x800F081F').Category
    Assert-Equal 'Service' (Get-UdCodeInfo '0x80070422').Category
    Assert-Equal 'Space' (Get-UdCodeInfo '0x80070070').Category
    Assert-Equal 'Upgrade' (Get-UdCodeInfo '0xC1900101').Category
    Assert-Equal 'Recovery' (Get-UdCodeInfo '0x80070643').Category
    Assert-True (Get-UdCodeInfo '0x80070643').Known
    Assert-True ((Get-UdCategoryAdvice 'Recovery') -match 'KB5028997')
}

It 'says what kind of code an unknown one is, and says it is not in the table' {
    $a = Get-UdCodeInfo '0x80244999'
    Assert-Equal 'Network' $a.Category
    Assert-True (-not $a.Known)
    $b = Get-UdCodeInfo '0x8007001F'
    Assert-Equal 'ERROR_GEN_FAILURE' $b.Name
    Assert-True ($b.Meaning -match 'device')
    Assert-Equal 'Installer' (Get-UdCodeInfo '0x800F0991').Category
    Assert-Equal 'Network' (Get-UdCodeInfo '0x80072F00').Category
    Assert-Equal 'Windows error 17' (Get-UdCodeInfo '0x80070011').Name
    Assert-Equal 'Other' (Get-UdCodeInfo '0x12345678').Category
}

It 'explain prints the meaning, the advice and the source' {
    $out = & { Show-UdExplain -Code '0x800F081F' } 6>&1 | Out-String
    Assert-True ($out -match 'CBS_E_SOURCE_MISSING') $out
    Assert-True ($out -match 'Repair Windows system files') $out
    Assert-True ($out -match 'Microsoft Learn') $out
    $bad = & { Show-UdExplain -Code 'abc' } 6>&1 | Out-String
    Assert-True ($bad -match 'not an error code') $bad
}
