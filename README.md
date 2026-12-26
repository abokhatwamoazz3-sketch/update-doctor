# update-doctor

Windows Update keeps failing with a code like `0x80242006` and a "Retry" button. update-doctor reads the codes, tells you in plain words what each one means, and runs **only the repair that matches**, instead of the usual "reset everything" script.

- **Reads the real failures.** It goes through Windows Update's own history (falling back to the event log), groups the failures by update, and leaves out failures that installed fine later.
- **Explains 57 error codes** in plain words, each with its Microsoft source. Codes it does not know are still decoded: which part of Windows they come from and what the number means.
- **Matching repairs only.** A damaged download gets a cache reset. A damaged system file store gets DISM and SFC. Disabled update services get switched back on. Nothing runs "just in case".
- **Finds the quiet blockers**: a restart Windows is waiting for, low disk space (with Microsoft's own numbers), a wrong clock, paused updates, a leftover company update server (WSUS) policy, a metered connection.
- **Upgrade rollbacks (0xC1900101)**: reads the setup log and names the setup phase and the driver file that stopped it.
- **Careful by design.** The two heavy repairs always ask first, renamed folders are kept (not deleted), policies are explained and never changed, and service changes can be undone.

Windows 10 and 11. Runs on the Windows PowerShell that is already on every Windows PC, so there is nothing to install. Works in any Windows language: it reads codes, registry values and service names, not text on screen.

> Status: version 0.1. The logic is tested with fakes on every push, and a read-only scan runs on a real Windows machine in CI. It has not had many runs on real broken PCs yet. Please [report what you see](../../issues/new?template=bug_report.md), especially codes it does not explain.

## Quick start

1. Download the ZIP (green **Code** button > **Download ZIP**) and extract it.
2. Double-click **Start.bat**. Click **Yes** when Windows asks for administrator rights.
3. Choose **1. Scan**. If it recommends a repair, choose **2. Repair**, then restart and try Windows Update again.

From a PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 scan                  # why updates fail (changes nothing)
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 explain 0x80070643    # what one code means (no admin needed)
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 fix                   # choose repairs
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 fix -Yes              # Recommended changes only; never the two heavy repairs
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 fix -Yes -Only reset-download-cache
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 scan -Days 90         # look further back (default 30 days)
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 undo                  # put service settings back
powershell -ExecutionPolicy Bypass -File .\updatedoc.ps1 history               # what update-doctor changed
```

Write codes in hex, like `0x80070002`.

## What it looks like

A PC where a monthly update keeps failing because of a damaged download (output from the test profile `corrupt-download`; the update name is made up):

```

update-doctor 0.1.0
  Microsoft Windows 11 Home, build 26200
  1 update(s) failing in the last 30 days.

    [FOUND] Updates that failed to install
      1 update(s) keep failing.
      - 2026-12 Cumulative Update for Windows 11 Version 25H2 for x64-based Systems
      (KB5999001): failed 2 times, last on Dec 19.
      - 0x8007000D (ERROR_INVALID_DATA): The downloaded update is invalid or damaged. The
      download was corrupted; Microsoft says to download the update again.
      - 0x80242006 (WU_E_UH_INVALIDMETADATA): The update could not be installed because its
      description data is broken. A damaged file in the update download cache.
      - To do: Use the fix "Reset the update download cache" below, then restart and try
      again.

    [FOUND] Waiting for a restart
      Windows is waiting for a restart (Windows Update).
      - To do: restart the PC (use Restart, not Shut down: with Fast Startup on, Shut down
      does not fully restart Windows), then check for updates again.

 1. [RECOMMENDED] Reset the update download cache
      Error code(s) 0x80242006, 0x8007000D mean a downloaded update is damaged. The cache
      now holds 2.0 GB.
      - Restart first: Windows is waiting for one, and it is the smaller step. Reset the
      cache if the update still fails after the restart.
      Why: Your error codes point at a damaged download. Windows downloads updates again
      into a fresh, empty cache.
      You give up: The Update history list in Settings starts empty (the updates stay
      installed). The old folders are renamed, not deleted.

    [OK] Repair Windows system files (DISM and SFC)
      DISM's quick check found the system file store healthy.
```

## What it checks

| Check | What it looks at | Repair | Notes |
|---|---|---|---|
| `failed-updates` | Failed installs in the last 30 days, grouped by update, each code explained | Advice per code | Failures that installed later are left out |
| `reset-download-cache` | Codes that mean a damaged download (0x80242006, 0x8007000D, ...) | Stops the update services, renames `SoftwareDistribution` and `catroot2` to `*.old-<date>`, starts the services again | Asks first. Nothing is deleted. The Update history list in Settings starts empty; installed updates stay |
| `component-store` | Codes that mean a damaged system file store (0x800F081F, 0x800F0831, 0x80073712, ...) and DISM's read-only quick check | `DISM /Online /Cleanup-Image /RestoreHealth`, then `sfc /scannow` | Asks first. 15-45 minutes, needs the internet |
| `services` | Windows Update, BITS, Cryptographic Services, Windows Modules Installer set to Disabled | Back to the start type Windows ships with | Undoable |
| `pending-reboot` | The three places Windows records a pending restart | Advice | |
| `low-space` | Free space on the system drive | Advice | Microsoft: monthly updates need 2-3 GB or more, feature updates 6-11 GB or more |
| `clock` | PC clock against a Microsoft web server's time | Advice | A wrong clock breaks secure connections |
| `policy-blocks` | Update policies (WSUS, NoAutoUpdate, deferrals, version pinning), pauses, metered connection | Advice only | Never changed: they are often set on purpose |
| `upgrade-rollback` | 0xC1900101 and the setup logs | Advice: the phase and the driver files setup names | Logs: `$Windows.~BT\Sources\Rollback` and `Windows\Panther` |

Never touched: update policies, the recovery partition, drivers, and your files. `fix -Yes` never runs the cache reset or DISM/SFC unless you name them with `-Only`.

## Where the explanations come from

Every code in `src/Knowledge.ps1` names its source:

- Microsoft Learn, [Windows Update common errors and mitigation](https://learn.microsoft.com/troubleshoot/windows-client/deployment/common-windows-update-errors)
- Microsoft Learn, [Windows Update error codes by component](https://learn.microsoft.com/windows/deployment/update/windows-update-error-reference)
- Microsoft Learn, [Windows upgrade error codes](https://learn.microsoft.com/windows/deployment/upgrade/upgrade-error-codes) and [upgrade log files](https://learn.microsoft.com/windows/deployment/upgrade/log-files)
- Microsoft Support, [Free up space for Windows updates](https://support.microsoft.com/help/4013876)
- Microsoft's notes on KB5034441 failing with 0x80070643 and KB5028997 (resizing the recovery partition)
- For other `0x8007xxxx` codes: the standard Windows system error with that number

## Where things are kept

Undo journal and logs: `%LOCALAPPDATA%\update-doctor`. To check the clock, it asks `https://www.microsoft.com/` for its time (one request, only the time is read). Nothing else is sent anywhere.

To put a renamed cache back by hand (rarely useful): stop the Windows Update, BITS and Cryptographic services, delete the new `SoftwareDistribution` folder, and rename `SoftwareDistribution.old-<date>` back.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/GOOD_FIRST_ISSUES.md](docs/GOOD_FIRST_ISSUES.md). The most useful contribution is an error code that update-doctor does not explain yet, with a Microsoft source.

## License

MIT
