<#
.SYNOPSIS
  update-doctor: explains why Windows Update fails, in plain words, and runs
  only the repair that matches the error code.

.EXAMPLE
  .\updatedoc.ps1                    # menu
  .\updatedoc.ps1 scan               # what is wrong (changes nothing)
  .\updatedoc.ps1 fix                # choose repairs
  .\updatedoc.ps1 fix -Yes           # run Recommended changes (never the cache reset or DISM/SFC unless named with -Only)
  .\updatedoc.ps1 fix -Yes -Only reset-download-cache
  .\updatedoc.ps1 explain 0x80070643 # what a code means
  .\updatedoc.ps1 undo               # put service settings back
  .\updatedoc.ps1 history            # what update-doctor changed
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][ValidateSet('menu', 'scan', 'fix', 'undo', 'history', 'explain', 'help')][string]$Command = 'menu',
    [Parameter(Position = 1)][string]$Code,
    [string[]]$Only,
    [switch]$Yes,
    [switch]$IncludeOptional,
    [switch]$All,
    [int]$Days = 30,
    [switch]$NoElevate,
    [switch]$PauseAtEnd,
    [string]$DataDir
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'src\Platform.ps1')
. (Join-Path $PSScriptRoot 'src\Knowledge.ps1')
. (Join-Path $PSScriptRoot 'src\Analysis.ps1')
. (Join-Path $PSScriptRoot 'src\Scan.ps1')
. (Join-Path $PSScriptRoot 'src\Core.ps1')
. (Join-Path $PSScriptRoot 'src\Ui.ps1')
foreach ($checkFile in Get-UdCheckFiles (Join-Path $PSScriptRoot 'checks')) { . $checkFile }
if ($DataDir) { $script:UdDataDir = $DataDir }

if ($Command -eq 'help') { Get-Help $PSCommandPath -Detailed; return }
if ($Command -eq 'explain') {
    if (-not $Code) { $Code = Read-Host 'Error code (like 0x80070002)' }
    Show-UdExplain -Code $Code
    return
}

# Services, DISM and the update folders need administrator rights.
if (-not $NoElevate -and $Command -ne 'history' -and -not (Test-UdAdmin)) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath), $Command, '-PauseAtEnd', '-Days', $Days)
    foreach ($p in 'Yes', 'IncludeOptional', 'All') { if ((Get-Variable $p -ValueOnly)) { $argList += "-$p" } }
    if ($Only) { $argList += '-Only'; $argList += ($Only -join ',') }
    if ($DataDir) { $argList += '-DataDir'; $argList += ('"{0}"' -f $DataDir) }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList | Out-Null
        Write-Host 'Continuing in the administrator window.'
        return
    } catch {
        Write-Host 'Administrator rights were not given; reading what can be read without them.' -ForegroundColor Yellow
    }
}

$logDir = Join-Path (Get-UdDataDir) 'logs'
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
try { Start-Transcript -Path (Join-Path $logDir ((Get-Date).ToString('yyyyMMdd-HHmmss') + "-$Command.log")) | Out-Null } catch { }

try {
    function Get-FactsOnce {
        if (-not $script:factsCache) { Write-Host 'Reading the update history and settings (this can take a minute)...' -ForegroundColor DarkGray; $script:factsCache = Get-UdFacts -Days $Days }
        return $script:factsCache
    }
    function Show-Scan { $f = Get-FactsOnce; Show-UdFacts $f; [void](Show-UdScan -Results (Invoke-UdChecks -Facts $f -Only $Only)) }
    switch ($Command) {
        'scan' { Show-Scan; Write-UdLine ''; Write-UdLine 'Nothing was changed. Run "fix" to choose repairs.' Cyan }
        'fix' { [void](Invoke-UdFixCommand -Facts (Get-FactsOnce) -Yes:$Yes -IncludeOptional:$IncludeOptional -Only $Only) }
        'undo' { [void](Invoke-UdUndoCommand -All:$All -Yes:$Yes) }
        'history' { Show-UdHistory }
        'menu' {
            while ($true) {
                Write-UdLine ''
                Write-UdLine 'update-doctor' Cyan
                Write-UdLine '  1. Scan: why updates fail (changes nothing)'
                Write-UdLine '  2. Repair: choose what to fix'
                Write-UdLine '  3. Explain an error code'
                Write-UdLine '  4. Undo: put service settings back'
                Write-UdLine '  5. History'
                Write-UdLine '  Q. Quit'
                $c = Read-Host 'Choose'
                switch -Regex ($c) {
                    '^\s*1' { Show-Scan }
                    '^\s*2' { [void](Invoke-UdFixCommand -Facts (Get-FactsOnce)); $script:factsCache = $null }
                    '^\s*3' { Show-UdExplain -Code (Read-Host 'Error code (like 0x80070002)') }
                    '^\s*4' { [void](Invoke-UdUndoCommand); $script:factsCache = $null }
                    '^\s*5' { Show-UdHistory }
                    '^\s*[qQ]' { return }
                }
            }
        }
    }
} finally {
    try { Stop-Transcript | Out-Null } catch { }
    if ($PauseAtEnd) { Read-Host 'Press Enter to close' | Out-Null }
}
