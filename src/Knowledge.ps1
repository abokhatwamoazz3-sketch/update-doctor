# Knowledge.ps1
# What Windows Update error codes mean, in plain words, and which check helps.
#
# Sources (Microsoft):
#   [MS-ERR]  "Windows Update common errors and mitigation"
#             https://learn.microsoft.com/troubleshoot/windows-client/deployment/common-windows-update-errors
#   [MS-REF]  "Windows Update error codes by component"
#             https://learn.microsoft.com/windows/deployment/update/windows-update-error-reference
#   [MS-UPG]  "Windows upgrade error codes"
#             https://learn.microsoft.com/windows/deployment/upgrade/upgrade-error-codes
#   [MS-LOG]  "Windows upgrade log files"
#             https://learn.microsoft.com/windows/deployment/upgrade/log-files
#   [MS-SPACE] "Free up space for Windows updates" https://support.microsoft.com/help/4013876
#   [MS-WINRE] Microsoft's post on KB5034441 failing with 0x80070643 (recovery partition too small),
#             which points to KB5028997 for resizing the partition.
#   [WIN32]   0x8007xxxx codes are Windows system error xxxx (HRESULT_FROM_WIN32); the
#             names are the standard Windows error names.
#
# Only meanings from these sources are listed. Add a code with its source in a
# pull request (see CONTRIBUTING.md).

# Categories decide which check helps:
#   Download        a downloaded file is broken: reset-download-cache
#   DownloadMaybe   could be the download cache: reset-download-cache (optional)
#   ComponentStore  Windows' own store of system files is damaged: component-store
#   Network         Windows cannot reach the update servers
#   SecureConnection the secure (HTTPS) connection failed: clock
#   Service         an update service is stopped or disabled: services
#   Restart         a restart is needed first: pending-reboot
#   Space           not enough free space: low-space
#   Upgrade         a big yearly upgrade rolled back, usually because of a driver: upgrade-rollback
#   UpgradeBlocked  the PC or an app blocks the upgrade
#   Policy          a setting or organization policy stops updates: policy-blocks
#   Permission      Windows was refused access to a file or setting
#   Locked          another program (often antivirus) held a file open
#   Interrupted     the update was stopped part way (shutdown, sleep, cancel)
#   Recovery        the Windows recovery partition is too small for the update
#   Installer       an installer inside the update failed
#   Other           no single cause

$script:UdCodes = [ordered]@{
    # ---- Download ----
    '0x80242006' = @{ Name = 'WU_E_UH_INVALIDMETADATA'; Category = 'Download'; Meaning = 'The update could not be installed because its description data is broken.'; Cause = 'A damaged file in the update download cache.'; Source = 'MS-ERR' }
    '0x8007000D' = @{ Name = 'ERROR_INVALID_DATA'; Category = 'Download'; Meaning = 'The downloaded update is invalid or damaged.'; Cause = 'The download was corrupted; Microsoft says to download the update again.'; Source = 'MS-ERR' }
    '0x8024200D' = @{ Name = 'WU_E_UH_NEEDANOTHERDOWNLOAD'; Category = 'Download'; Meaning = 'The update was not installed because it needs to be downloaded again.'; Cause = 'The copy in the download cache cannot be used.'; Source = 'MS-REF' }
    '0x80246007' = @{ Name = 'WU_E_DM_NOTDOWNLOADED'; Category = 'Download'; Meaning = 'The update has not been downloaded.'; Cause = 'The download did not finish or was lost from the cache.'; Source = 'MS-REF' }
    '0x80240034' = @{ Name = 'WU_E_DOWNLOAD_FAILED'; Category = 'DownloadMaybe'; Meaning = 'The update failed to download.'; Cause = 'A broken connection or a damaged download cache.'; Source = 'MS-REF' }
    '0x80070002' = @{ Name = 'ERROR_FILE_NOT_FOUND'; Category = 'DownloadMaybe'; Meaning = 'Windows could not find a file the update needs.'; Cause = 'Often a half-finished download; the exact file is named in C:\Windows\Logs\CBS\CBS.log.'; Source = 'WIN32' }
    '0x80070003' = @{ Name = 'ERROR_PATH_NOT_FOUND'; Category = 'DownloadMaybe'; Meaning = 'Windows could not find a folder the update needs.'; Cause = 'Microsoft says to search C:\Windows\Logs\CBS\CBS.log for ", error" at the time of the failure.'; Source = 'MS-ERR' }

    # ---- Component store ----
    '0x800F081F' = @{ Name = 'CBS_E_SOURCE_MISSING'; Category = 'ComponentStore'; Meaning = 'A file the update needs is missing from Windows'' store of system files.'; Cause = 'The component store is damaged.'; Source = 'MS-ERR' }
    '0x800F0831' = @{ Name = 'CBS_E_STORE_CORRUPTION'; Category = 'ComponentStore'; Meaning = 'The component store (Windows'' store of system files) is damaged.'; Cause = 'No single cause is named; DISM and SFC repair it.'; Source = 'MS-ERR' }
    '0x800F0825' = @{ Name = 'CBS_E_CANNOT_UNINSTALL'; Category = 'ComponentStore'; Meaning = 'A package could not be removed.'; Cause = 'A component was only partly installed, which damages the component store.'; Source = 'MS-ERR' }
    '0x80070570' = @{ Name = 'ERROR_FILE_CORRUPT'; Category = 'ComponentStore'; Meaning = 'A file or folder is damaged and cannot be read.'; Cause = 'The component store is damaged.'; Source = 'MS-ERR' }
    '0x80073701' = @{ Name = 'ERROR_SXS_ASSEMBLY_MISSING'; Category = 'ComponentStore'; Meaning = 'A part of Windows the update needs is missing.'; Cause = 'A component was only partly installed.'; Source = 'MS-ERR' }
    '0x8007371B' = @{ Name = 'ERROR_SXS_TRANSACTION_CLOSURE_INCOMPLETE'; Category = 'ComponentStore'; Meaning = 'Parts the update needs are not all present.'; Cause = 'The component store is damaged.'; Source = 'MS-ERR' }
    '0x80073712' = @{ Name = 'ERROR_SXS_COMPONENT_STORE_CORRUPT'; Category = 'ComponentStore'; Meaning = 'The component store (Windows'' store of system files) is damaged.'; Cause = 'No single cause is named; DISM and SFC repair it.'; Source = 'WIN32' }

    # ---- Network ----
    '0x80072EFD' = @{ Name = 'ERROR_INTERNET_CANNOT_CONNECT'; Category = 'Network'; Meaning = 'Windows could not connect to the update server in time.'; Cause = 'A firewall, proxy, VPN or filter blocks Microsoft''s download addresses.'; Source = 'MS-ERR' }
    '0x80072EFE' = @{ Name = 'WININET_E_CONNECTION_ABORTED'; Category = 'Network'; Meaning = 'The connection to the update server was cut off.'; Cause = 'The network, a proxy or a filter dropped the download.'; Source = 'MS-ERR' }
    '0x80D02002' = @{ Name = 'TIME_OUT_ERRORS'; Category = 'Network'; Meaning = 'The download timed out.'; Cause = 'A firewall, proxy or filter blocks Microsoft''s download addresses.'; Source = 'MS-ERR' }
    '0x80072EE2' = @{ Name = 'WININET_E_TIMEOUT'; Category = 'Network'; Meaning = 'The update server did not answer in time.'; Cause = 'Windows cannot reach the update servers.'; Source = 'MS-ERR' }
    '0x80072EE7' = @{ Name = 'ERROR_INTERNET_NAME_NOT_RESOLVED'; Category = 'Network'; Meaning = 'The update server''s name could not be looked up.'; Cause = 'No internet, or a DNS problem.'; Source = 'WIN32' }
    '0x8024402C' = @{ Name = 'WU_E_PT_WINHTTP_NAME_NOT_RESOLVED'; Category = 'Network'; Meaning = 'The update server or proxy name could not be looked up.'; Cause = 'No internet, a DNS problem or a wrong proxy setting.'; Source = 'MS-REF' }
    '0x80244022' = @{ Name = 'WU_E_PT_HTTP_STATUS_SERVICE_UNAVAIL'; Category = 'Network'; Meaning = 'The update server said it is busy (HTTP 503).'; Cause = 'The server is overloaded or cannot be reached. Trying later often works.'; Source = 'MS-ERR' }
    '0x80244018' = @{ Name = 'WU_E_PT_HTTP_STATUS_FORBIDDEN'; Category = 'Network'; Meaning = 'The update server refused the request (HTTP 403).'; Cause = 'Often a proxy or web filter in between.'; Source = 'MS-REF' }
    '0x80244017' = @{ Name = 'WU_E_PT_HTTP_STATUS_DENIED'; Category = 'Network'; Meaning = 'The request needed a sign-in (HTTP 401).'; Cause = 'A proxy that asks for a password.'; Source = 'MS-REF' }
    '0x8024401B' = @{ Name = 'WU_E_PT_HTTP_STATUS_PROXY_AUTH_REQ'; Category = 'Network'; Meaning = 'A proxy asked for a password (HTTP 407).'; Cause = 'Wrong proxy settings.'; Source = 'MS-ERR' }
    '0x8024001F' = @{ Name = 'WU_E_NO_CONNECTION'; Category = 'Network'; Meaning = 'There was no network connection.'; Cause = 'The PC was offline.'; Source = 'MS-REF' }
    '0x80200053' = @{ Name = 'BG_E_VALIDATION_FAILED'; Category = 'Network'; Meaning = 'The downloaded data did not check out.'; Cause = 'A firewall or filter changed the download.'; Source = 'MS-ERR' }
    '0x8024402F' = @{ Name = 'WU_E_PT_ECP_SUCCEEDED_WITH_ERRORS'; Category = 'Network'; Meaning = 'Some update files came back with errors.'; Cause = 'Microsoft names web filtering software as a cause.'; Source = 'MS-ERR' }

    # ---- Secure connection ----
    '0x80072F8F' = @{ Name = 'WININET_E_DECODING_FAILED'; Category = 'SecureConnection'; Meaning = 'The secure connection to the update server failed.'; Cause = 'Microsoft names TLS 1.2 not being set up (older Windows). A wrong date or time on the PC also breaks secure connections.'; Source = 'MS-ERR' }

    # ---- Services ----
    '0x80070422' = @{ Name = 'ERROR_SERVICE_DISABLED'; Category = 'Service'; Meaning = 'The Windows Update service is disabled or not running.'; Cause = 'Someone or some program turned the service off.'; Source = 'MS-ERR' }
    '0x80246008' = @{ Name = 'WU_E_DM_FAILTOCONNECTTOBITS'; Category = 'Service'; Meaning = 'Windows Update could not reach the Background Intelligent Transfer Service (BITS).'; Cause = 'BITS is disabled or not running.'; Source = 'MS-REF' }
    '0x8024A000' = @{ Name = 'WU_E_AU_NOSERVICE'; Category = 'Service'; Meaning = 'Automatic Updates could not take requests.'; Cause = 'The Windows Update service is not running.'; Source = 'MS-REF' }
    '0x800706BA' = @{ Name = 'RPC_S_SERVER_UNAVAILABLE'; Category = 'Service'; Meaning = 'A Windows service the update talks to was not available.'; Cause = 'A needed service is stopped or disabled.'; Source = 'WIN32' }

    # ---- Restart ----
    '0x80242014' = @{ Name = 'WU_E_UH_POSTREBOOTSTILLPENDING'; Category = 'Restart'; Meaning = 'The part of the update that runs after a restart has not run yet.'; Cause = 'The PC has not been restarted.'; Source = 'MS-ERR' }
    '0x80240016' = @{ Name = 'WU_E_INSTALL_NOT_ALLOWED'; Category = 'Restart'; Meaning = 'Another install was running, or a restart was still needed.'; Cause = 'A restart is pending.'; Source = 'MS-REF' }
    '0x80070BC9' = @{ Name = 'ERROR_FAIL_REBOOT_REQUIRED'; Category = 'Restart'; Meaning = 'The update failed and needs a restart to roll back.'; Cause = 'Microsoft also names a policy that changes how the Windows Installer or TrustedInstaller service starts.'; Source = 'MS-ERR' }
    '0xC1900107' = @{ Name = 'STATUS_SOME_NOT_MAPPED'; Category = 'Restart'; Meaning = 'A clean-up from an earlier upgrade attempt is still waiting.'; Cause = 'Microsoft says a restart often clears it.'; Source = 'MS-UPG' }

    # ---- Space ----
    '0x80070070' = @{ Name = 'ERROR_DISK_FULL'; Category = 'Space'; Meaning = 'The drive is full.'; Cause = 'Not enough free space for the update.'; Source = 'MS-UPG' }
    '0xC190020E' = @{ Name = 'MOSETUP_E_INSTALLDISKSPACE_BLOCK'; Category = 'Space'; Meaning = 'There is not enough free space to install the upgrade.'; Cause = 'Not enough free space.'; Source = 'MS-UPG' }

    # ---- Upgrades ----
    '0xC1900101' = @{ Name = 'Setup rollback'; Category = 'Upgrade'; Meaning = 'The upgrade was rolled back.'; Cause = 'Microsoft says this is most often a driver that does not work with the new version.'; Source = 'MS-UPG' }
    '0xC1900200' = @{ Name = 'MOSETUP_E_COMPAT_SYSREQ_BLOCK'; Category = 'UpgradeBlocked'; Meaning = 'This PC does not meet the requirements for the new version.'; Cause = 'The hardware is not supported.'; Source = 'MS-UPG' }
    '0xC1900208' = @{ Name = 'MOSETUP_E_COMPAT_INSTALLREQ_BLOCK'; Category = 'UpgradeBlocked'; Meaning = 'Setup found something that blocks the upgrade, such as an app that does not work with the new version.'; Cause = 'An incompatible app.'; Source = 'MS-UPG' }

    # ---- Policy ----
    '0x8024002E' = @{ Name = 'WU_E_WU_DISABLED'; Category = 'Policy'; Meaning = 'Getting updates from Microsoft''s own servers is not allowed on this PC.'; Cause = 'A policy points the PC at a company update server or blocks Windows Update.'; Source = 'MS-REF' }
    '0x8024D009' = @{ Name = 'WU_E_SETUP_SKIP_UPDATE'; Category = 'Policy'; Meaning = 'An update of Windows Update itself was skipped.'; Cause = 'The company update server (WSUS) is not sending it.'; Source = 'MS-ERR' }

    # ---- Permission ----
    '0x80070005' = @{ Name = 'E_ACCESSDENIED'; Category = 'Permission'; Meaning = 'Access was denied.'; Cause = 'File or registry permissions were changed. CBS.log names the file.'; Source = 'MS-ERR' }
    '0x80246017' = @{ Name = 'WU_E_DM_UNAUTHORIZED_LOCAL_USER'; Category = 'Permission'; Meaning = 'This user is not allowed to download updates.'; Cause = 'The account is not an administrator.'; Source = 'MS-ERR' }

    # ---- Locked by another program ----
    '0x80070020' = @{ Name = 'ERROR_SHARING_VIOLATION'; Category = 'Locked'; Meaning = 'Another program had a file open that the update needed.'; Cause = 'Microsoft says this is usually a non-Microsoft antivirus or filter driver.'; Source = 'MS-ERR' }
    '0x80240022' = @{ Name = 'WU_E_ALL_UPDATES_FAILED'; Category = 'Locked'; Meaning = 'Every update in the batch failed.'; Cause = 'Microsoft says the most common cause is antivirus blocking folders such as SoftwareDistribution.'; Source = 'MS-ERR' }

    # ---- Interrupted ----
    '0x8024A10A' = @{ Name = 'USO_E_SERVICE_SHUTTING_DOWN'; Category = 'Interrupted'; Meaning = 'The Windows Update service shut down while it was idle.'; Cause = 'The PC was left idle or went to sleep during the update.'; Source = 'MS-ERR' }
    '0x8024001E' = @{ Name = 'WU_E_SERVICE_STOP'; Category = 'Interrupted'; Meaning = 'The update stopped because the PC or the service was shutting down.'; Cause = 'A shutdown or restart during the update.'; Source = 'MS-REF' }
    '0x8024000B' = @{ Name = 'WU_E_CALL_CANCELLED'; Category = 'Interrupted'; Meaning = 'The operation was cancelled.'; Cause = 'Cancelled by you or by the service.'; Source = 'MS-ERR' }
    '0x80240020' = @{ Name = 'WU_E_NO_INTERACTIVE_USER'; Category = 'Interrupted'; Meaning = 'Nobody was signed in, so the install did not start.'; Cause = 'The update waits for a signed-in user.'; Source = 'MS-ERR' }
    '0x800F0821' = @{ Name = 'CBS_E_ABORT'; Category = 'Interrupted'; Meaning = 'Installing took too long and Windows gave up.'; Cause = 'A slow or very busy PC.'; Source = 'MS-ERR' }
    '0x800F0920' = @{ Name = 'CBS_E_HANG_DETECTED'; Category = 'Interrupted'; Meaning = 'Windows thought the install had stopped responding.'; Cause = 'A slow or very busy PC.'; Source = 'MS-ERR' }

    # ---- Recovery partition / installer ----
    '0x80070643' = @{ Name = 'ERROR_INSTALL_FAILURE'; Category = 'Recovery'; Meaning = 'An installer inside the update failed.'; Cause = 'For Windows Recovery Environment (WinRE) updates such as KB5034441, Microsoft says the recovery partition is too small (it needs 250 MB free).'; Source = 'MS-WINRE' }
    '0x8024200B' = @{ Name = 'WU_E_UH_INSTALLERFAILURE'; Category = 'Installer'; Meaning = 'The installer failed to install one or more updates.'; Cause = 'No single cause; CBS.log has the details.'; Source = 'MS-REF' }
    '0x800F0922' = @{ Name = 'CBS_E_INSTALLERS_FAILED'; Category = 'Installer'; Meaning = 'One of the installers inside the update failed.'; Cause = 'Microsoft documents one cause on Windows Server 2016 (missing write permission on C:\Windows\System32\spp). CBS.log has the details.'; Source = 'MS-ERR' }
    '0x80070490' = @{ Name = 'ERROR_NOT_FOUND'; Category = 'Installer'; Meaning = 'Something the update looked for was not found, often while installing a driver.'; Cause = 'Microsoft names a driver entry missing its architecture value in the registry.'; Source = 'MS-ERR' }
}

$script:UdSourceText = @{
    'MS-ERR' = 'Microsoft Learn, "Windows Update common errors and mitigation"'
    'MS-REF' = 'Microsoft Learn, "Windows Update error codes by component"'
    'MS-UPG' = 'Microsoft Learn, "Windows upgrade error codes"'
    'MS-WINRE' = 'Microsoft, KB5034441 and KB5028997 (resize the recovery partition)'
    'WIN32' = 'Standard Windows system error code'
}

# Windows system errors for 0x8007xxxx codes that are not in the table above.
$script:UdWin32 = @{
    2 = 'ERROR_FILE_NOT_FOUND: a file was not found.'
    3 = 'ERROR_PATH_NOT_FOUND: a folder was not found.'
    5 = 'ERROR_ACCESS_DENIED: access was denied.'
    13 = 'ERROR_INVALID_DATA: the data is invalid.'
    31 = 'ERROR_GEN_FAILURE: a device attached to the PC is not working.'
    32 = 'ERROR_SHARING_VIOLATION: another program is using the file.'
    112 = 'ERROR_DISK_FULL: the drive is full.'
    1058 = 'ERROR_SERVICE_DISABLED: the service is disabled.'
    1460 = 'ERROR_TIMEOUT: the operation timed out.'
    1603 = 'ERROR_INSTALL_FAILURE: an installer failed.'
    1722 = 'RPC_S_SERVER_UNAVAILABLE: a service could not be reached.'
}

$script:UdCategoryAdvice = @{
    Download = 'Use the fix "Reset the update download cache" below, then restart and try again.'
    DownloadMaybe = 'Check the internet connection first. If the same update keeps failing, the fix "Reset the update download cache" below is a safe next step.'
    ComponentStore = 'Use the fix "Repair Windows system files (DISM and SFC)" below. It needs the internet and can take 30 minutes.'
    Network = 'Turn off any VPN, proxy or web filter for a moment and try again. On a work or school network, ask IT whether Microsoft''s update addresses are blocked.'
    SecureConnection = 'Make sure the date, time and time zone are right (Settings > Time & language > Date & time > Sync now), then try again.'
    Service = 'Use the fix "Turn the update services back on" below, then restart.'
    Restart = 'Restart the PC (Restart, not Shut down), then try again.'
    Space = 'Free up space on the C: drive, then try again.'
    Upgrade = 'Update or remove the driver the setup log names, unplug devices you do not need, then try again.'
    UpgradeBlocked = 'Read what setup says is blocking: an app to update or remove, or hardware that is not supported.'
    Policy = 'A setting or your organization controls updates on this PC. See "Settings and policies that hold updates back" below.'
    Permission = 'Use an administrator account. If it still fails, C:\Windows\Logs\CBS\CBS.log names the file that was refused.'
    Locked = 'Turn off or uninstall non-Microsoft antivirus for a moment, or do a clean boot, then try again.'
    Interrupted = 'Keep the PC on and awake, plugged in, until the update finishes.'
    Recovery = 'If the failing update is a Windows Recovery Environment (WinRE) or "Safe OS" update, the recovery partition is too small; Microsoft''s KB5028997 shows how to resize it. For other updates, try again after a restart.'
    Installer = 'Look in C:\Windows\Logs\CBS\CBS.log for ", error" near the time of the failure; it names what failed.'
    Other = 'Look in C:\Windows\Logs\CBS\CBS.log for ", error" near the time of the failure.'
}

function ConvertTo-UdUInt32 {
    # PowerShell reads hex literals like 0x80070002 as negative numbers, and
    # Windows Update reports HRESULTs as signed numbers too.
    param([Parameter(Mandatory)][int64]$Value)
    if ($Value -lt 0) { return ($Value + 4294967296) }
    return $Value
}

function ConvertTo-UdCodeNumber {
    # Accepts 0x80070002, 80070002, -2147024894 or a number. Returns $null for text that is no code.
    param([Parameter(Mandatory)]$Code)
    if ($Code -is [int] -or $Code -is [int64] -or $Code -is [uint32] -or $Code -is [long]) { return ConvertTo-UdUInt32 -Value ([int64]$Code) }
    $t = ([string]$Code).Trim()
    if ($t -match '^(0x)?([0-9a-fA-F]{8})$') { return [int64][Convert]::ToUInt32($Matches[2], 16) }
    if ($t -match '^-?\d{1,10}$') {
        $n = [int64]$t
        if ($n -lt -2147483648 -or $n -gt 4294967295) { return $null }
        return ConvertTo-UdUInt32 -Value $n
    }
    return $null
}

function Format-UdHex {
    param([Parameter(Mandatory)][int64]$Value)
    return ('0x{0:X8}' -f [uint32](ConvertTo-UdUInt32 -Value $Value))
}

function Get-UdCodeInfo {
    # Returns Hex, Name, Meaning, Cause, Category, Source, Known for a code, or $null.
    param([Parameter(Mandatory)]$Code)
    $n = ConvertTo-UdCodeNumber -Code $Code
    if ($null -eq $n) { return $null }
    $hex = Format-UdHex -Value $n
    foreach ($key in $script:UdCodes.Keys) {
        if ($key -eq $hex) {
            $k = $script:UdCodes[$key]
            return [pscustomobject]@{ Hex = $hex; Name = $k.Name; Meaning = $k.Meaning; Cause = $k.Cause; Category = $k.Category; Source = $script:UdSourceText[$k.Source]; Known = $true }
        }
    }
    # Not in the table: say what kind of code it is. Compared as text, because
    # PowerShell reads hex literals above 0x7FFFFFFF as negative numbers.
    $low = [int]($n % 65536)
    $name = 'Unknown code'; $meaning = 'This code is not in update-doctor''s table.'; $cat = 'Other'; $cause = ''
    if ($hex.StartsWith('0x80244')) {
        $name = 'Windows Update Agent error'; $meaning = 'An error talking to the update server.'; $cat = 'Network'
    } elseif ($hex.StartsWith('0x8024') -or $hex.StartsWith('0x8020')) {
        $name = 'Windows Update Agent error'; $meaning = 'An error from the Windows Update program itself.'
    } elseif ($hex.StartsWith('0x800F')) {
        $name = 'Component servicing (CBS) error'; $meaning = 'An error from the part of Windows that installs updates into its store of system files.'; $cat = 'Installer'
    } elseif ($hex.StartsWith('0xC19')) {
        $name = 'Windows Setup error'; $meaning = 'An error from Windows Setup during a big version upgrade.'; $cat = 'UpgradeBlocked'
    } elseif ($hex.StartsWith('0x8007')) {
        if ($low -ge 12000 -and $low -le 12200) { $name = 'Internet connection error ' + $low; $meaning = 'A problem with the connection to the update server.'; $cat = 'Network' }
        elseif ($script:UdWin32.ContainsKey($low)) { $parts = $script:UdWin32[$low] -split ': ', 2; $name = $parts[0]; $meaning = 'Windows error ' + $low + ': ' + $parts[1] }
        else { $name = 'Windows error ' + $low; $meaning = 'Windows system error ' + $low + '.' }
    }
    return [pscustomobject]@{ Hex = $hex; Name = $name; Meaning = $meaning; Cause = $cause; Category = $cat; Source = ''; Known = $false }
}

function Get-UdCategoryAdvice {
    param([string]$Category)
    if ($Category -and $script:UdCategoryAdvice.ContainsKey($Category)) { return $script:UdCategoryAdvice[$Category] }
    return $script:UdCategoryAdvice['Other']
}

# 0xC1900101 extend codes: the first digit is the setup phase. [MS-UPG]
$script:UdSetupPhases = @{ 1 = 'the DOWNLEVEL phase, while the old Windows was still running'; 2 = 'the SAFE_OS phase, at the first restart'; 3 = 'the FIRST_BOOT phase, when the new version first started'; 4 = 'the OOBE_BOOT phase, while finishing setup'; 5 = 'the UNINSTALL phase' }

# Where setup writes its logs, by phase. [MS-LOG]
$script:UdSetupLogs = @(
    @{ Phase = 'Rollback'; Path = '$Windows.~BT\Sources\Rollback\setuperr.log' }
    @{ Phase = 'Down-level'; Path = '$Windows.~BT\Sources\Panther\setuperr.log' }
    @{ Phase = 'After the upgrade'; Path = 'Windows\Panther\setuperr.log' }
)
