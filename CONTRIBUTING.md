# Contributing to update-doctor

The goal: **explain why Windows Update fails, and run only the repair that matches the error.** No "reset everything" scripts, and no explanation without a source.

## How the code is laid out

```
updatedoc.ps1        entry point: menu and commands (scan, fix, undo, history, explain)
src/Platform.ps1     everything that touches Windows (update history, event log, services, registry, DISM, SFC, folders)
src/Knowledge.ps1    the error code table, the code reader and the advice per category
src/Analysis.ps1     pure functions: failures, grouping, resolved updates, setup log hints
src/Scan.ps1         gathers the facts once
src/Core.ps1         check registry, undo journal, engine
src/Ui.ps1           output and choosing
checks/*.ps1         one file per check
tests/               runner, fake platform, made-up PCs (Profiles.ps1), tests
```

Checks never call Windows directly; they get everything from the facts and change things through `src/Platform.ps1`, so the tests can fake it. A lint test enforces this.

## Adding an error code

Add a line to `$script:UdCodes` in `src/Knowledge.ps1`:

```powershell
'0x80070005' = @{ Name = 'E_ACCESSDENIED'; Category = 'Permission'; Meaning = '...'; Cause = '...'; Source = 'MS-ERR' }
```

- The key is `0x` and 8 upper-case hex digits.
- `Category` decides which check and advice apply (the list is at the top of the file).
- `Meaning` and `Cause` are plain words a non-technical person understands.
- `Source` must be one of the sources at the top of the file. If yours is new, add it there with the page title and link. A forum post is not a source.

The tests check every entry for these rules.

## Adding a check

Copy a check in `checks/` and fill in:

- `Id`, `Name`, `Impact` (Big, Medium, Small), `Why` (plain words), `Tradeoff` (what the user gives up).
- `Kind`: `Change` (needs `Apply` and `Undo`), `OneWay` (only `Apply`) or `Advice`.
- `AskFirst = $true` for anything heavy or hard to reverse: `fix -Yes` then skips it unless named with `-Only`.
- `Test` returns `New-UdResult` with a status: `Problem` (found, fixed by hand), `Recommended`, `Optional`, `Advice`, `Ok` or `NotApplicable`.

Then add a profile to `tests/Profiles.ps1` and a test. For a `Change`, the test applies the fix and undoes it.

## Running the tests

```bash
pwsh -File tests/Run-Tests.ps1                     # PowerShell 7 on Windows, macOS or Linux
pwsh -File tests/Run-Tests.ps1 -Filter cache
```

```powershell
powershell -ExecutionPolicy Bypass -File tests\Run-Tests.ps1    # Windows PowerShell 5.1
```

## Style

- Windows PowerShell 5.1 compatible and plain ASCII; the lint tests check this.
- Read codes, registry values and service names, never text on screen, so it works in every Windows language.
- Never change policies: explain them.
- Test data is made up: invented KB numbers, `example.test` servers, no real names.
