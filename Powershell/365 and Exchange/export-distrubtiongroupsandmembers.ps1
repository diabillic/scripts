<#
.SYNOPSIS
    List distribution groups and their members.

.DESCRIPTION
    Returns one object per distribution group, with the member addresses joined by
    semicolons. Mail-enabled security groups are left out. Changes nothing. Connect first
    with Connect-ExchangeOnline.

    import-distrogroupsandmembers.ps1 reads the same columns.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\export-distrubtiongroupsandmembers.ps1

    Lists the groups on screen.

.EXAMPLE
    .\export-distrubtiongroupsandmembers.ps1 | Export-Csv -Path .\groups.csv -NoTypeInformation -Encoding utf8

    Saves a file that import-distrogroupsandmembers.ps1 can read.

.EXAMPLE
    .\export-distrubtiongroupsandmembers.ps1 | Where-Object { -not $_.Members }

    Finds empty groups.

.NOTES
    Requires the ExchangeOnlineManagement module and the View-Only Recipients role.
    Members without an email address aren't listed.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param()

Set-StrictMode -Version 3.0

$groupParams = @{
    ResultSize           = 'Unlimited'
    RecipientTypeDetails = 'MailUniversalDistributionGroup'
    ErrorAction          = 'Stop'
}
foreach ($group in Get-DistributionGroup @groupParams) {
    $address = "$($group.PrimarySmtpAddress)"
    try {
        $members = @(Get-DistributionGroupMember -Identity $address -ResultSize Unlimited -ErrorAction Stop)
    } catch {
        $PSCmdlet.WriteError($_)
        continue
    }

    [pscustomobject]@{
        GroupName  = $group.DisplayName
        GroupEmail = $address
        Members    = @($members | ForEach-Object { "$($_.PrimarySmtpAddress)" } | Where-Object { $_ }) -join ';'
    }
}
