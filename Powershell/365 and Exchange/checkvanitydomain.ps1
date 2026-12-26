# Install the Office 365 PowerShell module
Install-Module MSOnline
 
# Import the module, if it's installed already
Import-Module MSOnline
 
# Connect to Office 365 using a global admin account w/o MFA
Connect-Msolservice
 
# domain name
$Domain = 'contoso.com'
$Filter = "*@$Domain"
 
# List all Office 365 users with a UPN using the domain name
Get-MsolUser -DomainName $Domain | Format-List UserPrincipalName
 
# List all Office 365 users with a proxy address using the domain name
Get-MsolUser | Where-Object {$_.ProxyAddresses -like $Filter}
 
# List all Office 365 groups with a proxy address using the domain name
Get-MsolGroup | Where-Object {$_.ProxyAddresses -like $Filter}
 
# List all Office 365 groups with an email address using the domain name
Get-MsolGroup | Where-Object {$_.EmailAddress -like $Filter}