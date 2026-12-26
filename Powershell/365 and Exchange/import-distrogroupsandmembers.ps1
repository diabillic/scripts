<#
.SYNOPSIS
    Create distribution groups and add their members from a CSV file.

.DESCRIPTION
    Reads the file made by export-distrubtiongroupsandmembers.ps1. Creates each group that
    doesn't exist yet and adds the listed members. Removes nobody. Returns one object per
    group. Connect first with Connect-ExchangeOnline.

.PARAMETER Path
    The CSV file. It needs the columns GroupName, GroupEmail and Members, with the member
    addresses separated by semicolons.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\import-distrogroupsandmembers.ps1 -Path .\groups.csv -WhatIf

    Shows what would be created.

.EXAMPLE
    .\import-distrogroupsandmembers.ps1 -Path .\groups.csv

    Creates the groups and adds the members.

.EXAMPLE
    .\import-distrogroupsandmembers.ps1 -Path .\groups.csv | Where-Object FailedMembers

    Runs the import and lists groups with members that couldn't be added.

.NOTES
    Requires the ExchangeOnlineManagement module and the Recipient Management role group.
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidateScript({
            if (-not (Test-Path -LiteralPath $_ -PathType Leaf)) { throw "File not found: $_" }
            $true
        })]
    [string]$Path
)

Set-StrictMode -Version 3.0

$rows = @(Import-Csv -LiteralPath $Path)
$columns = @(if ($rows) { $rows[0].PSObject.Properties.Name })
$missing = @('GroupName', 'GroupEmail', 'Members' | Where-Object { $_ -notin $columns })
if ($missing) {
    throw "'$Path' has no rows or lacks these columns: $($missing -join ', ')"
}

foreach ($row in $rows) {
    $address = $row.GroupEmail
    $status = 'Exists'
    $added = 0
    $failed = @()

    if (-not (Get-DistributionGroup -Identity $address -ErrorAction SilentlyContinue)) {
        $status = 'Skipped'
        if ($PSCmdlet.ShouldProcess($address, 'Create distribution group')) {
            $groupParams = @{
                Name               = $row.GroupName
                # An alias can't contain @, so only the part before it is used.
                Alias              = ($address -split '@')[0]
                PrimarySmtpAddress = $address
                Type               = 'Distribution'
                ErrorAction        = 'Stop'
            }
            try {
                $null = New-DistributionGroup @groupParams
                $status = 'Created'
            } catch {
                $PSCmdlet.WriteError($_)
                $status = 'Failed'
            }
        }
    }

    if ($status -ne 'Failed') {
        foreach ($member in $row.Members -split '\s*;\s*' | Where-Object { $_ }) {
            if (-not $PSCmdlet.ShouldProcess($address, "Add member $member")) { continue }
            try {
                Add-DistributionGroupMember -Identity $address -Member $member -Confirm:$false -ErrorAction Stop
                $added++
            } catch {
                $PSCmdlet.WriteError($_)
                $failed += $member
            }
        }
    }

    [pscustomobject]@{
        GroupName     = $row.GroupName
        GroupEmail    = $address
        Status        = $status
        MembersAdded  = $added
        FailedMembers = $failed -join ';'
    }
}
