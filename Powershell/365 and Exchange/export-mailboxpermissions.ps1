<#
.SYNOPSIS
    List who has access to each mailbox.

.DESCRIPTION
    Returns one object per mailbox and user with access, for every mailbox type. Leaves out
    each mailbox's access to itself. Changes nothing. Connect first with
    Connect-ExchangeOnline.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\export-mailboxpermissions.ps1

    Lists the permissions on screen.

.EXAMPLE
    .\export-mailboxpermissions.ps1 | Export-Csv -Path .\permissions.csv -NoTypeInformation -Encoding utf8

    Saves them to a file.

.EXAMPLE
    .\export-mailboxpermissions.ps1 | Where-Object { -not $_.IsInherited -and $_.AccessRights -match 'FullAccess' }

    Shows full access that was granted directly.

.NOTES
    Requires the ExchangeOnlineManagement module and the View-Only Recipients role.
    Makes one request per mailbox, so a large tenant takes a while.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param()

Set-StrictMode -Version 3.0

foreach ($mailbox in Get-Mailbox -ResultSize Unlimited -ErrorAction Stop) {
    try {
        $permissions = @(Get-MailboxPermission -Identity $mailbox.PrimarySmtpAddress -ErrorAction Stop)
    } catch {
        $PSCmdlet.WriteError($_)
        continue
    }

    foreach ($permission in $permissions | Where-Object { "$($_.User)" -ne 'NT AUTHORITY\SELF' }) {
        [pscustomobject]@{
            Mailbox            = $mailbox.DisplayName
            MailboxSmtpAddress = "$($mailbox.PrimarySmtpAddress)"
            MailboxType        = "$($mailbox.RecipientTypeDetails)"
            User               = "$($permission.User)"
            # Joined because Export-Csv writes the type name for a list.
            AccessRights       = $permission.AccessRights -join ','
            IsInherited        = $permission.IsInherited
            Deny               = $permission.Deny
        }
    }
}
