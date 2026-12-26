# Good first issues

1. **More error codes**: add codes you have seen fail, with a Microsoft source (see CONTRIBUTING.md). Codes asked about often: 0x800F0991, 0x8024A105, 0x80240438.
2. **CBS.log reader**: for 0x80070002, 0x80070003 and 0x800F0922, find the `, error` lines near the failure time in `C:\Windows\Logs\CBS\CBS.log` and show the file they name.
3. **Recovery partition size**: for 0x80070643 on a recovery update, read the recovery partition's free space (`reagentc /info` and the partition table) and say how much is missing.
4. **Proxy check**: for network codes, read the WinHTTP proxy setting and say when one is set.
5. **Report**: `updatedoc.ps1 report` to save the scan as a Markdown file for a support forum, with the PC name and user name hidden.
6. **Setup compatibility scan**: for 0xC1900208, read the CompatData XML in the setup folder and name the blocking app.
7. **Translations**: the explanations live in `src/Knowledge.ps1`; a way to load them in other languages.
