#Requires -Modules Az.Accounts, Az.Storage, AzFilesHybrid

<#
.SYNOPSIS
    Join an Azure storage account to Active Directory and set up a profile share.

.DESCRIPTION
    Creates a computer account for the storage account in Active Directory, checks that the
    join worked, then sets the NTFS permissions on the root of the share so that each user can
    create a profile folder and open only their own. Returns one object with the result.

    Authenticated Users and Users lose the access that new folders would inherit. Existing
    folders keep any permissions that were set on them directly.

.PARAMETER ResourceGroupName
    Resource group of the storage account.

.PARAMETER StorageAccountName
    The storage account to join. Active Directory limits computer names to 15 characters, so
    a longer name needs a different approach: see Join-AzStorageAccount -SamAccountName.

.PARAMETER ShareName
    The profile share. It must exist.

.PARAMETER OrganizationalUnit
    Distinguished name of the OU for the computer account. Pick one where passwords don't
    expire, or the share stops working when the account's password does.

.PARAMETER DriveLetter
    A free drive letter to use while the permissions are set.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\storage_domainjoin.ps1 -ResourceGroupName rg-avd -StorageAccountName stprofiles01 -ShareName profiles -OrganizationalUnit 'OU=Storage,DC=contoso,DC=com' -WhatIf

    Shows what would be done.

.EXAMPLE
    .\storage_domainjoin.ps1 -ResourceGroupName rg-avd -StorageAccountName stprofiles01 -ShareName profiles -OrganizationalUnit 'OU=Storage,DC=contoso,DC=com'

    Joins the account and sets the permissions, asking before each.

.EXAMPLE
    .\storage_domainjoin.ps1 -ResourceGroupName rg-avd -StorageAccountName stprofiles01 -ShareName profiles -OrganizationalUnit 'OU=Storage,DC=contoso,DC=com' -DriveLetter Y -Confirm:$false

    Uses drive Y and doesn't ask.

.NOTES
    Run it in Windows PowerShell 5.1 on a domain-joined machine that can reach the share on
    port 445. Your account needs rights to create computer accounts in the OU, and Contributor
    on the storage account. Connect first with Connect-AzAccount. Install AzFilesHybrid from
    Microsoft's azure-files-samples repository.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName,

    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9]{3,15}$')]
    [string]$StorageAccountName,

    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9]([a-z0-9-]{1,61})[a-z0-9]$')]
    [string]$ShareName,

    [Parameter(Mandatory)]
    [ValidatePattern('DC=[^,]+$')]
    [string]$OrganizationalUnit,

    [Parameter()]
    [ValidatePattern('^[D-Z]$')]
    [string]$DriveLetter = 'Z'
)

Set-StrictMode -Version 3.0

if (-not (Get-AzContext)) { throw 'Not signed in to Azure. Run Connect-AzAccount first.' }
if (Test-Path -LiteralPath "${DriveLetter}:\") { throw "Drive ${DriveLetter}: is in use. Pick another with -DriveLetter." }

$account = @{ ResourceGroupName = $ResourceGroupName; Name = $StorageAccountName }

function Get-DirectoryService {
    [CmdletBinding()]
    [OutputType([string])]
    param()
    $auth = (Get-AzStorageAccount @account -ErrorAction Stop).AzureFilesIdentityBasedAuth
    if ($auth) { "$($auth.DirectoryServiceOptions)" } else { 'None' }
}

if ((Get-DirectoryService) -ne 'AD' -and
    $PSCmdlet.ShouldProcess($StorageAccountName, "Join to Active Directory in $OrganizationalUnit")) {
    $joinParams = @{
        ResourceGroupName                   = $ResourceGroupName
        StorageAccountName                  = $StorageAccountName
        DomainAccountType                   = 'ComputerAccount'
        OrganizationalUnitDistinguishedName = $OrganizationalUnit
        ErrorAction                         = 'Stop'
    }
    $null = Join-AzStorageAccount @joinParams
    if ((Get-DirectoryService) -ne 'AD') {
        throw "The join finished, but '$StorageAccountName' doesn't use Active Directory. Run Debug-AzStorageAccountAuth."
    }
}

$permissionsSet = $false
if ($PSCmdlet.ShouldProcess("$StorageAccountName/$ShareName", 'Set NTFS permissions on the share root')) {
    $hostName = ([uri](Get-AzStorageAccount @account -ErrorAction Stop).PrimaryEndpoints.File).Host
    $secureKey = [securestring]::new()
    foreach ($character in @(Get-AzStorageAccountKey @account -ErrorAction Stop)[0].Value.ToCharArray()) {
        $secureKey.AppendChar($character)
    }
    $driveParams = @{
        Name        = $DriveLetter
        PSProvider  = 'FileSystem'
        Root        = "\\$hostName\$ShareName"
        Credential  = [pscredential]::new("localhost\$StorageAccountName", $secureKey)
        # icacls is a separate program and only sees drives that Windows itself has mapped.
        Persist     = $true
        Scope       = 'Global'
        ErrorAction = 'Stop'
    }
    $null = New-PSDrive @driveParams
    try {
        $changes = @(
            , @('/remove:g', 'Authenticated Users')
            , @('/remove:g', 'Users')
            , @('/remove:g', 'CREATOR OWNER')
            , @('/grant', 'Users:(NP)(M)')
            , @('/grant', 'CREATOR OWNER:(OI)(CI)(IO)(F)')
        )
        foreach ($change in $changes) {
            $output = & icacls.exe "${DriveLetter}:\" $change 2>&1
            if ($LASTEXITCODE -ne 0) {
                throw "icacls $($change -join ' ') failed: $($output -join ' ')"
            }
        }
        $permissionsSet = $true
    } finally {
        Remove-PSDrive -Name $DriveLetter -Scope Global -Force -Confirm:$false
    }
}

[pscustomobject]@{
    StorageAccountName = $StorageAccountName
    ShareName          = $ShareName
    DirectoryService   = Get-DirectoryService
    PermissionsSet     = $permissionsSet
}
