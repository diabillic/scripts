#Requires -Modules Microsoft.Graph.Users, Microsoft.Graph.Groups

<#
.SYNOPSIS
    Find the users and groups that use a domain.

.DESCRIPTION
    Lists every user whose sign-in name or email address is in the domain, and every group
    with an email address in it. That includes Microsoft 365 groups. Use it before you remove
    a domain from a tenant. Returns one object per address. Changes nothing.

.PARAMETER Domain
    The domain to look for, without the @. Subdomains don't count as a match.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\checkvanitydomain.ps1 -Domain contoso.com

    Lists everything that uses contoso.com.

.EXAMPLE
    .\checkvanitydomain.ps1 -Domain contoso.com | Group-Object -Property ObjectType, Field -NoElement

    Counts them by kind.

.EXAMPLE
    .\checkvanitydomain.ps1 -Domain contoso.com | Export-Csv -Path .\domain-use.csv -NoTypeInformation

    Saves the list to a file.

.NOTES
    Requires Microsoft.Graph.Users and Microsoft.Graph.Groups. Connect first:
    Connect-MgGraph -Scopes User.Read.All, Group.Read.All
    Mail contacts and app registrations can use a domain too, and aren't checked here.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$Domain
)

Set-StrictMode -Version 3.0

if (-not (Get-MgContext)) {
    throw 'Not connected to Microsoft Graph. Run: Connect-MgGraph -Scopes User.Read.All, Group.Read.All'
}
$filter = "*@$Domain"

foreach ($user in Get-MgUser -All -Property id, displayName, userPrincipalName, proxyAddresses -ErrorAction Stop) {
    if ($user.UserPrincipalName -like $filter) {
        [pscustomobject]@{
            ObjectType = 'User'
            Name       = $user.DisplayName
            Field      = 'UserPrincipalName'
            Value      = $user.UserPrincipalName
            Id         = $user.Id
        }
    }
    foreach ($address in $user.ProxyAddresses | Where-Object { $_ -like $filter }) {
        [pscustomobject]@{
            ObjectType = 'User'
            Name       = $user.DisplayName
            Field      = 'ProxyAddress'
            Value      = $address
            Id         = $user.Id
        }
    }
}

foreach ($group in Get-MgGroup -All -Property id, displayName, proxyAddresses -ErrorAction Stop) {
    foreach ($address in $group.ProxyAddresses | Where-Object { $_ -like $filter }) {
        [pscustomobject]@{
            ObjectType = 'Group'
            Name       = $group.DisplayName
            Field      = 'ProxyAddress'
            Value      = $address
            Id         = $group.Id
        }
    }
}
