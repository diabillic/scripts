# Connect to Office 365
Connect-MsolService

# Get all distribution groups
$groups = Get-MsolGroup -All | Where-Object {$_.GroupType -eq "Distribution"}

# Create an empty array to store the group data
$groupData = @()

# Loop through the distribution groups and get their members
foreach ($group in $groups) {
    $members = Get-MsolGroupMember -GroupObjectId $group.ObjectId | Select-Object DisplayName,EmailAddress
    $membersEmails = $members.EmailAddress -join ";"
    $groupData += [PSCustomObject]@{
        GroupName = $group.DisplayName
        GroupEmail = $group.EmailAddress
        Members = $membersEmails
    }
}

# Export the group data to a CSV file
$groupData | Export-Csv -Path "C:\path\to\output.csv" -NoTypeInformation