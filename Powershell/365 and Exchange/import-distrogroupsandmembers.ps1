# Connect to Office 365
Connect-MsolService

# Import the CSV file
$csv = Import-Csv -Path "C:\path\to\file.csv"

# Loop through the rows in the CSV file and create the distribution groups
foreach ($row in $csv) {
    $groupName = $row.GroupName
    $groupEmail = $row.GroupEmail
    $groupMembers = $row.Members -split ';'

    # Create the distribution group
    $group = New-DistributionGroup -Name $groupName -Alias $groupEmail -Type "Distribution"

    # Add the members to the group
    foreach ($member in $groupMembers) {
        Add-DistributionGroupMember -Identity $groupEmail -Member $member
    }
}