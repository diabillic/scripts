#Requires -Modules ActiveDirectory

<#
.SYNOPSIS
    Remove one domain's email addresses from Active Directory users.

.DESCRIPTION
    Finds users with a proxy address in the domain and removes those addresses. A user whose
    primary address (SMTP: in capitals) is in the domain keeps it unless you add
    -IncludePrimary, because removing it leaves the user without a primary address. Returns
    one object per address.

.PARAMETER Domain
    The email domain to remove, without the @.

.PARAMETER SearchBase
    Only look in this OU. Leave it out to search the whole domain.

.PARAMETER IncludePrimary
    Remove primary addresses too. Set new ones first, or mail for these users breaks.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\strip_proxyaddress.ps1 -Domain contoso.com -WhatIf

    Lists the addresses that would be removed.

.EXAMPLE
    .\strip_proxyaddress.ps1 -Domain contoso.com -SearchBase 'OU=Staff,DC=fabrikam,DC=com'

    Works on one OU and asks before each user.

.EXAMPLE
    .\strip_proxyaddress.ps1 -Domain contoso.com -Confirm:$false | Export-Csv -Path .\removed.csv -NoTypeInformation

    Removes them without asking and keeps a record.

.NOTES
    Requires the ActiveDirectory module and write access to the users.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$Domain,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$SearchBase,

    [Parameter()]
    [switch]$IncludePrimary
)

Set-StrictMode -Version 3.0

$userParams = @{
    Filter      = "proxyAddresses -like '*@$Domain'"
    Properties  = 'proxyAddresses'
    ErrorAction = 'Stop'
}
if ($SearchBase) { $userParams['SearchBase'] = $SearchBase }

foreach ($user in Get-ADUser @userParams) {
    $matching = @($user.proxyAddresses | Where-Object { $_ -like "*@$Domain" })
    $primary = @($matching | Where-Object { $_ -clike 'SMTP:*' })
    $remove = @(if ($IncludePrimary) { $matching } else { $matching | Where-Object { $_ -cnotlike 'SMTP:*' } })

    $action = 'Skipped'
    if ($remove -and $PSCmdlet.ShouldProcess($user.DistinguishedName, "Remove $($remove -join ', ')")) {
        $setParams = @{
            Identity    = $user.DistinguishedName
            Remove      = @{ proxyAddresses = [string[]]$remove }
            Confirm     = $false
            ErrorAction = 'Stop'
        }
        try {
            Set-ADUser @setParams
            $action = 'Removed'
        } catch {
            $PSCmdlet.WriteError($_)
            $action = 'Failed'
        }
    }

    foreach ($address in $matching) {
        [pscustomobject]@{
            User    = $user.SamAccountName
            Address = $address
            Action  = if ($address -in $primary -and -not $IncludePrimary) { 'KeptPrimary' } else { $action }
        }
    }
}
