# Changelog

## 0.1.0 (first release)

- Reads Windows Update's history (event log as a fallback), groups failures by update, and leaves out failures that installed later.
- Explains 57 error codes in plain words with their Microsoft source, and decodes unknown ones by kind.
- 9 checks: failed updates, download cache reset, system file repair (DISM + SFC), update services, pending restart, free space, clock, policies and pauses, upgrade rollback (0xC1900101) with the setup phase and driver files.
- Heavy repairs always ask first; renamed folders are kept; service changes are undoable; policies are never changed.
- `explain <code>` works without administrator rights.
