#Requires -Modules Microsoft.Graph.Users

<#
.SYNOPSIS
    Move Entra ID users from their onmicrosoft.com name to your own domain.

.DESCRIPTION
    Finds accounts whose user principal name ends with onmicrosoft.com and gives them
    the new domain. Guests are left out, and so are accounts synced from Active Directory,
    which have to be changed there. The account you're signed in with is skipped. People sign
    in with this name, so tell them first. Returns one object per user.

.PARAMETER Domain
    The new domain, without the @. It must be verified in the tenant.

.PARAMETER ExcludeUserPrincipalName
    Accounts to leave alone. Name your emergency access accounts here.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\Update_AAD_UPNSuffix.ps1 -Domain contoso.com -WhatIf

    Lists the names that would change.

.EXAMPLE
    .\Update_AAD_UPNSuffix.ps1 -Domain contoso.com -ExcludeUserPrincipalName breakglass@contoso.onmicrosoft.com

    Leaves the emergency account alone and asks before each of the others.

.EXAMPLE
    .\Update_AAD_UPNSuffix.ps1 -Domain contoso.com -Confirm:$false | Export-Csv -Path .\renamed.csv -NoTypeInformation

    Changes everyone without asking and keeps a record.

.NOTES
    Requires Microsoft.Graph.Users. Connect first:
    Connect-MgGraph -Scopes User.ReadWrite.All
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$Domain,

    [Parameter()]
    [string[]]$ExcludeUserPrincipalName = @()
)

Set-StrictMode -Version 3.0

$context = Get-MgContext
if (-not $context) {
    throw 'Not connected to Microsoft Graph. Run: Connect-MgGraph -Scopes User.ReadWrite.All'
}
$excluded = @($ExcludeUserPrincipalName) + @($context.Account)

$userParams = @{
    All         = $true
    Property    = 'id', 'userPrincipalName', 'userType', 'onPremisesSyncEnabled'
    ErrorAction = 'Stop'
}
$users = @(Get-MgUser @userParams |
        Where-Object { $_.UserType -ne 'Guest' -and $_.UserPrincipalName -like '*.onmicrosoft.com' })

foreach ($user in $users) {
    $oldName = $user.UserPrincipalName
    $newName = "$(($oldName -split '@')[0])@$Domain"
    $action = 'Skipped'

    if ($oldName -in $excluded) {
        $action = 'Excluded'
    } elseif ($user.OnPremisesSyncEnabled) {
        $action = 'Synced'
    } elseif ($PSCmdlet.ShouldProcess($oldName, "Rename to $newName")) {
        try {
            Update-MgUser -UserId $user.Id -UserPrincipalName $newName -Confirm:$false -ErrorAction Stop
            $action = 'Changed'
        } catch {
            $PSCmdlet.WriteError($_)
            $action = 'Failed'
        }
    }
    [pscustomobject]@{ OldName = $oldName; NewName = $newName; Action = $action }
}
