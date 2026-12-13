#requires -Version 5.1
<#
.SYNOPSIS
    Collect effective security groups and account configuration for one user.
.DESCRIPTION
    Original read-only diagnostic. Reports contain sensitive directory metadata. Store securely.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Server,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Identity,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$OutputPath
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory -ErrorAction Stop
$run = Join-Path $OutputPath ('AD-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $run -Force | Out-Null
$results = [ordered]@{}
function Invoke-Check {
    param([string]$Name,[scriptblock]$Check)
    try {
        $data = @(& $Check)
        $results[$Name] = [ordered]@{ Status = 'Collected'; Count = $data.Count; Data = $data; Error = $null }
    } catch {
        $results[$Name] = [ordered]@{ Status = 'Error'; Count = 0; Data = @(); Error = $_.Exception.Message }
        Write-Warning ('{0}: {1}' -f $Name,$_.Exception.Message)
    }
}
function Complete-Report {
    $report = [ordered]@{ GeneratedUtc = [datetime]::UtcNow.ToString('o'); Server = $Server; Checks = $results }
    $report | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $run 'report.json') -Encoding UTF8
    $rows = foreach ($name in $results.Keys) {
        $item = $results[$name]
        if ($item.Count -gt 0) {
            $item.Data | Export-Csv -LiteralPath (Join-Path $run ($name + '.csv')) -NoTypeInformation -Encoding UTF8
        }
        [pscustomobject]@{ Check = $name; Status = $item.Status; Count = $item.Count; Error = $item.Error }
    }
    $rows | ConvertTo-Html -Title 'AD diagnostic evidence' -PreContent '<h1>AD diagnostic evidence</h1><p>Collected is not a health verdict. Review the JSON and CSV evidence.</p>' | Set-Content -LiteralPath (Join-Path $run 'summary.html') -Encoding UTF8
    Write-Host ('Reports saved to: ' + $run)
    if (@($results.Values | Where-Object { $_.Status -eq 'Error' }).Count -gt 0) { exit 2 }
}

$user = Get-ADUser -Identity $Identity -Server $Server -Properties PasswordNeverExpires,PasswordNotRequired,DoesNotRequirePreAuth,UseDESKeyOnly,TrustedForDelegation,TrustedToAuthForDelegation,AccountNotDelegated,AdminCount,ServicePrincipalName,msDS-AllowedToDelegateTo,msDS-SupportedEncryptionTypes,LastLogonDate,PasswordLastSet
Invoke-Check 'account' {
    $user | Select-Object SamAccountName,Enabled,PasswordNeverExpires,PasswordNotRequired,DoesNotRequirePreAuth,UseDESKeyOnly,TrustedForDelegation,TrustedToAuthForDelegation,AccountNotDelegated,AdminCount,LastLogonDate,PasswordLastSet,@{n='EncryptionTypes';e={$_.'msDS-SupportedEncryptionTypes'}},@{n='SPNs';e={$_.ServicePrincipalName -join ';'}},@{n='DelegationTargets';e={$_.'msDS-AllowedToDelegateTo' -join ';'}}
}
Invoke-Check 'authorization_groups' {
    Get-ADAccountAuthorizationGroup -Identity $user.DistinguishedName -Server $Server | Select-Object Name,GroupScope,GroupCategory,@{n='SID';e={$_.SID.Value}},DistinguishedName
}
Invoke-Check 'resultant_password_policy' {
    $policy = Get-ADUserResultantPasswordPolicy -Identity $user.DistinguishedName -Server $Server
    if (-not $policy) { $policy = Get-ADDefaultDomainPasswordPolicy -Server $Server }
    $policy | Select-Object Name,MinPasswordLength,PasswordHistoryCount,ComplexityEnabled,ReversibleEncryptionEnabled,MaxPasswordAge,MinPasswordAge,LockoutThreshold,LockoutDuration,LockoutObservationWindow
}
Complete-Report
