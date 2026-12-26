**What this changes**

**Source** (Microsoft page for a new code or repair, or a real case before/after)

**Checklist**
- [ ] Tests pass (`pwsh -File tests/Run-Tests.ps1`)
- [ ] New codes name a source in `src/Knowledge.ps1`
- [ ] `Why` and `Tradeoff` explain the benefit and the cost
- [ ] Heavy or hard-to-reverse repairs have `AskFirst = $true`
- [ ] README table updated (if a check was added)
- [ ] Tried on real Windows: version, or "not tried"
