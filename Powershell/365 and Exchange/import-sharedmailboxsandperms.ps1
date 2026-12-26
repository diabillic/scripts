<#
.SYNOPSIS
    Create shared mailboxes and their permissions from a CSV file.

.DESCRIPTION
    Reads the file made by export-sharedmailboxpermissions.ps1. Creates each shared mailbox
    that doesn't exist yet, then adds the listed access rights. Rights that are already there
    stay as they are, and nothing is removed. Inherited and Deny entries are skipped. Returns
    one object per action. Connect first with Connect-ExchangeOnline.

.PARAMETER Path
    The CSV file. It needs the columns MailboxName, MailboxAlias, MailboxDisplayName,
    MailboxSmtpAddress, User and AccessRights.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\import-sharedmailboxsandperms.ps1 -Path .\shared.csv -WhatIf

    Shows what would be created and granted.

.EXAMPLE
    .\import-sharedmailboxsandperms.ps1 -Path .\shared.csv

    Creates the mailboxes and grants access.

.EXAMPLE
    .\import-sharedmailboxsandperms.ps1 -Path .\shared.csv | Where-Object Status -eq 'Failed'

    Runs the import and lists what didn't work.

.NOTES
    Requires the ExchangeOnlineManagement module and the Recipient Management role group.
    When you move to another tenant, change the domains in the file first.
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
$needed = 'MailboxName', 'MailboxAlias', 'MailboxDisplayName', 'MailboxSmtpAddress', 'User', 'AccessRights'
$columns = @(if ($rows) { $rows[0].PSObject.Properties.Name })
$missing = @($needed | Where-Object { $_ -notin $columns })
if ($missing) {
    throw "'$Path' has no rows or lacks these columns: $($missing -join ', ')"
}

foreach ($group in $rows | Group-Object -Property MailboxSmtpAddress) {
    $first = $group.Group[0]
    $address = $group.Name

    if (-not (Get-Mailbox -Identity $address -ErrorAction SilentlyContinue)) {
        $status = 'Skipped'
        if ($PSCmdlet.ShouldProcess($address, 'Create shared mailbox')) {
            $mailboxParams = @{
                Shared             = $true
                Name               = $first.MailboxName
                Alias              = $first.MailboxAlias
                DisplayName        = $first.MailboxDisplayName
                PrimarySmtpAddress = $address
                ErrorAction        = 'Stop'
            }
            try {
                $null = New-Mailbox @mailboxParams
                $status = 'Done'
            } catch {
                $PSCmdlet.WriteError($_)
                $status = 'Failed'
            }
        }
        [pscustomobject]@{ Mailbox = $address; Action = 'Create'; User = $null; AccessRights = $null; Status = $status }
        if ($status -eq 'Failed') { continue }
    }

    foreach ($row in $group.Group) {
        $isInherited = 'IsInherited' -in $columns -and $row.IsInherited -eq 'True'
        $isDeny = 'Deny' -in $columns -and $row.Deny -eq 'True'
        if (-not $row.User -or $isInherited -or $isDeny) { continue }

        $status = 'Skipped'
        if ($PSCmdlet.ShouldProcess($address, "Give $($row.User) $($row.AccessRights)")) {
            $permissionParams = @{
                Identity        = $address
                User            = $row.User
                AccessRights    = @($row.AccessRights -split '\s*,\s*' | Where-Object { $_ })
                InheritanceType = 'All'
                Confirm         = $false
                ErrorAction     = 'Stop'
            }
            try {
                $null = Add-MailboxPermission @permissionParams
                $status = 'Done'
            } catch {
                $PSCmdlet.WriteError($_)
                $status = 'Failed'
            }
        }
        [pscustomobject]@{
            Mailbox      = $address
            Action       = 'Grant'
            User         = $row.User
            AccessRights = $row.AccessRights
            Status       = $status
        }
    }
}
