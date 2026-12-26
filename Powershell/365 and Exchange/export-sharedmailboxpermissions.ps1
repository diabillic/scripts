# Connect to Office 365
Connect-MsolService

# Get all shared mailboxes
$mailboxes = Get-Mailbox -ResultSize Unlimited -RecipientTypeDetails SharedMailbox

# Create an empty array to store the permission data
$permissionData = @()

# Loop through the mailboxes and get their permissions
foreach ($mailbox in $mailboxes) {
    $permissions = Get-MailboxPermission -Identity $mailbox.Identity
    foreach ($permission in $permissions) {
        $permissionData += [PSCustomObject]@{
            MailboxName = $mailbox.Name
            MailboxAlias = $mailbox.Alias
            MailboxUPN = $mailbox.UserPrincipalName
            MailboxDisplayName = $mailbox.DisplayName
            MailboxSmtpAddress = $mailbox.PrimarySmtpAddress
            User = $permission.User
            AccessRights = $permission.AccessRights
        }
    }
}

# Export the permission data to a CSV file
$permissionData | Export-Csv -Path "C:\path\to\output.csv" -NoTypeInformation
