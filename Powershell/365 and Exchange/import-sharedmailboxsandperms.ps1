# Import the CSV file with mailbox and permission data
$mailboxData = Import-Csv -Path "C:\path\to\mailbox_permissions.csv"

# Connect to Office 365
Connect-MsolService

# Loop through the mailbox data and create the shared mailboxes
foreach ($mailbox in $mailboxData) {
    New-Mailbox -Name $mailbox.MailboxName -Alias $mailbox.MailboxAlias -UserPrincipalName $mailbox.MailboxUPN -DisplayName $mailbox.MailboxDisplayName -Shared
}

# Loop through the mailbox data and assign the permissions
foreach ($mailbox in $mailboxData) {
    $permissions = $mailbox.AccessRights -split ","
    $mailboxPermission = Get-MailboxPermission -Identity $mailbox.MailboxSmtpAddress -User $mailbox.User -ErrorAction SilentlyContinue
    if (!$mailboxPermission) {
        Add-MailboxPermission -Identity $mailbox.MailboxSmtpAddress -User $mailbox.User -AccessRights $permissions
    }
    else {
        Set-MailboxPermission -Identity $mailbox.MailboxSmtpAddress -User $mailbox.User -AccessRights $permissions
    }
}