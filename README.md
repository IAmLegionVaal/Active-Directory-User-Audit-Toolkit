# Active Directory User Audit Toolkit

A PowerShell toolkit for L1/L2 Active Directory user checks and selected guarded account repairs.

## Audit

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\AD_User_Audit_Toolkit.ps1 -Identity jsmith
```

## Repair

Preview a change:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\AD_User_Repair_Toolkit.ps1 -Identity jsmith -UnlockAccount -DryRun
```

Examples:

```powershell
.\AD_User_Repair_Toolkit.ps1 -Identity jsmith -UnlockAccount
.\AD_User_Repair_Toolkit.ps1 -Identity jsmith -EnableAccount
.\AD_User_Repair_Toolkit.ps1 -Identity jsmith -RequirePasswordChange -ClearPasswordNeverExpires
.\AD_User_Repair_Toolkit.ps1 -Identity contractor1 -SetAccountExpiration '2026-12-31'
.\AD_User_Repair_Toolkit.ps1 -Identity contractor1 -ClearAccountExpiration
```

## Repair behavior

- Requires an elevated Windows PowerShell session and the RSAT Active Directory module.
- Saves a JSON snapshot of the selected user before any modification.
- Supports explicit unlock, enable, disable, password-change-at-next-logon, password-expiry and account-expiration actions.
- Refuses protected administrative users and refuses to disable the current signed-in account.
- Supports `-DryRun`, confirmation or `-Yes`, timestamped action logs and post-change verification.
- Returns `0` for success, `2` for invalid input, `3` for missing privileges or prerequisites, `4` for cancellation, `5` for action failure and `6` for verification failure.

## Safety

The repair script modifies only the explicitly selected user. It does not reset passwords, change group membership, move or delete accounts, or apply bulk changes from the audit report.

## Author

Dewald Pretorius — L2 IT Support Engineer

## Advanced user security audit

```powershell
.\Invoke-ADUserSecurityAudit.ps1 -Server dc01.contoso.example -Identity jsmith -OutputPath C:\SecureReports
```

Account security flags, SPNs, delegation configuration, effective security authorization groups and resultant password policy. Requires directory access and a reachable global catalog for authorization groups. Configuration flags are evidence, not confirmed vulnerabilities; cross-domain resource permissions are not calculated.

Requires Windows PowerShell 5.1, RSAT ActiveDirectory and appropriate read permissions; optional checks may require additional Microsoft modules. Reports contain sensitive directory metadata; use an access-controlled local output folder and do not commit reports. The script returns exit code 2 if a collected check errors; terminating prerequisites fail separately. `Collected` means evidence was retrieved, not that a check passed. Omitted optional checks are not assessed. Existing audit and repair entry points are unchanged.

Design inspiration: [ADEssentials](https://github.com/EvotecIT/ADEssentials). This implementation uses native Microsoft cmdlets; no upstream source or automatic third-party installation is included.

Validation: run in an authorised Windows AD lab with a reachable DC and repeat with denied access/unreachable DC. Review partial error reporting and confirm no directory changes. Live AD validation is required before production use.
