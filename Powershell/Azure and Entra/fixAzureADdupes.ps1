#Requires -Modules Microsoft.Graph.Users

<#
.SYNOPSIS
    Link a cloud user to its Active Directory account by setting the ImmutableId.

.DESCRIPTION
    Use this when directory sync made a duplicate, or can't match a user because the
    ImmutableId is empty or wrong. Returns the old and the new value, so keep the output in
    case you need to go back.

    The steps around it:
    1. Move the AD user to an OU that isn't synced and run a delta sync.
    2. Clear the old link in AD if it's wrong:
       Set-ADUser -Identity <name> -Clear 'mS-DS-ConsistencyGuid'
    3. Run this script with the AD user's ObjectGUID.
    4. Move the AD user back and run a delta sync.

.PARAMETER UserPrincipalName
    The cloud user to change.

.PARAMETER ObjectGuid
    The AD user's ObjectGUID. The script converts it to an ImmutableId.

.PARAMETER ImmutableId
    The ImmutableId itself, if you already have it, or the old value to go back to.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\fixAzureADdupes.ps1 -UserPrincipalName jo@contoso.com -ObjectGuid 748b2d72-706b-42f8-8b25-82fd8733860f -WhatIf

    Shows the current value and the new one without changing it.

.EXAMPLE
    .\fixAzureADdupes.ps1 -UserPrincipalName jo@contoso.com -ObjectGuid (Get-ADUser -Identity jo).ObjectGUID

    Takes the ObjectGUID straight from Active Directory and asks before changing the user.

.EXAMPLE
    .\fixAzureADdupes.ps1 -UserPrincipalName jo@contoso.com -ImmutableId 'ci2LdGtw+EKLJYL9hzOGDw=='

    Sets a value you already have.

.NOTES
    Requires Microsoft.Graph.Users. Connect first:
    Connect-MgGraph -Scopes User.ReadWrite.All
    For a user with an admin role you need a higher role than theirs.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'Guid')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$UserPrincipalName,

    [Parameter(Mandatory, ParameterSetName = 'Guid')]
    [ValidateScript({ if ($_ -eq [guid]::Empty) { throw 'The ObjectGUID is empty.' } else { $true } })]
    [guid]$ObjectGuid,

    [Parameter(Mandatory, ParameterSetName = 'ImmutableId')]
    [ValidateNotNullOrEmpty()]
    [string]$ImmutableId
)

Set-StrictMode -Version 3.0

if (-not (Get-MgContext)) {
    throw 'Not connected to Microsoft Graph. Run: Connect-MgGraph -Scopes User.ReadWrite.All'
}
$newId = if ($PSCmdlet.ParameterSetName -eq 'Guid') {
    [Convert]::ToBase64String($ObjectGuid.ToByteArray())
} else {
    $ImmutableId
}

$userParams = @{
    UserId      = $UserPrincipalName
    Property    = 'id', 'userPrincipalName', 'onPremisesImmutableId', 'onPremisesSyncEnabled'
    ErrorAction = 'Stop'
}
$user = Get-MgUser @userParams
if ($user.OnPremisesSyncEnabled) {
    throw "$UserPrincipalName is still synced from Active Directory. Move the AD user out of sync and run a delta sync first."
}

$action = 'Skipped'
if ($user.OnPremisesImmutableId -ceq $newId) {
    $action = 'AlreadySet'
} elseif ($PSCmdlet.ShouldProcess($user.UserPrincipalName, "Change ImmutableId from '$($user.OnPremisesImmutableId)' to '$newId'")) {
    Update-MgUser -UserId $user.Id -OnPremisesImmutableId $newId -Confirm:$false -ErrorAction Stop
    $action = 'Changed'
}
[pscustomobject]@{
    UserPrincipalName = $user.UserPrincipalName
    OldImmutableId    = $user.OnPremisesImmutableId
    NewImmutableId    = $newId
    Action            = $action
}
