#Requires -Modules ActiveDirectory

<#
.SYNOPSIS
    Move Active Directory users from one UPN suffix to another.

.DESCRIPTION
    Finds users under an OU whose user principal name ends with the old suffix and gives them
    the new one. The part before the @ stays the same. People sign in with this name, so tell
    them first. Returns one object per user.

.PARAMETER OldSuffix
    The suffix to replace, without the @, for example contoso.local.

.PARAMETER NewSuffix
    The new suffix, without the @. Add it in Active Directory Domains and Trusts first.

.PARAMETER SearchBase
    The OU or domain to work in, as a distinguished name.

.PARAMETER Server
    Domain controller to use. Leave it out to let Active Directory pick one.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\Update_UPNSuffix.ps1 -OldSuffix contoso.local -NewSuffix contoso.com -SearchBase 'DC=contoso,DC=local' -WhatIf

    Lists the names that would change.

.EXAMPLE
    .\Update_UPNSuffix.ps1 -OldSuffix contoso.local -NewSuffix contoso.com -SearchBase 'OU=Pilot,DC=contoso,DC=local'

    Changes one OU and asks before each user.

.EXAMPLE
    .\Update_UPNSuffix.ps1 -OldSuffix contoso.local -NewSuffix contoso.com -SearchBase 'DC=contoso,DC=local' -Server dc01 -Confirm:$false

    Changes everyone through one domain controller without asking.

.NOTES
    Requires the ActiveDirectory module and write access to the users.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*$')]
    [string]$OldSuffix,

    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$NewSuffix,

    [Parameter(Mandatory)]
    [ValidatePattern('DC=')]
    [string]$SearchBase,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$Server
)

Set-StrictMode -Version 3.0

$common = @{ ErrorAction = 'Stop' }
if ($Server) { $common['Server'] = $Server }

foreach ($user in Get-ADUser -Filter "UserPrincipalName -like '*@$OldSuffix'" -SearchBase $SearchBase @common) {
    $newName = "$(($user.UserPrincipalName -split '@')[0])@$NewSuffix"
    $action = 'Skipped'
    if ($PSCmdlet.ShouldProcess($user.UserPrincipalName, "Rename to $newName")) {
        try {
            Set-ADUser -Identity $user.DistinguishedName -UserPrincipalName $newName -Confirm:$false @common
            $action = 'Changed'
        } catch {
            $PSCmdlet.WriteError($_)
            $action = 'Failed'
        }
    }
    [pscustomobject]@{ OldName = $user.UserPrincipalName; NewName = $newName; Action = $action }
}
