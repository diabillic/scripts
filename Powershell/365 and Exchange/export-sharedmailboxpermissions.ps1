<#
.SYNOPSIS
    List who has access to each shared mailbox.

.DESCRIPTION
    Returns one object per shared mailbox and user with access. Leaves out each mailbox's
    access to itself. Changes nothing. Connect first with Connect-ExchangeOnline.

    import-sharedmailboxsandperms.ps1 reads the same columns, so you can use this to move
    shared mailboxes to another tenant.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\export-sharedmailboxpermissions.ps1

    Lists the permissions on screen.

.EXAMPLE
    .\export-sharedmailboxpermissions.ps1 | Export-Csv -Path .\shared.csv -NoTypeInformation -Encoding utf8

    Saves a file that import-sharedmailboxsandperms.ps1 can read.

.EXAMPLE
    .\export-sharedmailboxpermissions.ps1 | Where-Object User -like '*@fabrikam.com'

    Finds access held by one domain's users.

.NOTES
    Requires the ExchangeOnlineManagement module and the View-Only Recipients role.
    Mailboxes nobody else can open aren't listed.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param()

Set-StrictMode -Version 3.0

foreach ($mailbox in Get-Mailbox -ResultSize Unlimited -RecipientTypeDetails SharedMailbox -ErrorAction Stop) {
    try {
        $permissions = @(Get-MailboxPermission -Identity $mailbox.PrimarySmtpAddress -ErrorAction Stop)
    } catch {
        $PSCmdlet.WriteError($_)
        continue
    }

    foreach ($permission in $permissions | Where-Object { "$($_.User)" -ne 'NT AUTHORITY\SELF' }) {
        [pscustomobject]@{
            MailboxName        = $mailbox.Name
            MailboxAlias       = $mailbox.Alias
            MailboxUPN         = $mailbox.UserPrincipalName
            MailboxDisplayName = $mailbox.DisplayName
            MailboxSmtpAddress = "$($mailbox.PrimarySmtpAddress)"
            User               = "$($permission.User)"
            # Joined because Export-Csv writes the type name for a list.
            AccessRights       = $permission.AccessRights -join ','
            IsInherited        = $permission.IsInherited
            Deny               = $permission.Deny
        }
    }
}
