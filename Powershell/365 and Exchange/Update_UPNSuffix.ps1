Import-Module ActiveDirectory
$oldSuffix = "Non-Publicly Routable FQDN"
$newSuffix = "Public FQDN"
$ou = "DC=domain,DC=local"
$server = "DC"
Get-ADUser -SearchBase $ou -filter * | ForEach-Object {
$newUpn = $_.UserPrincipalName.Replace($oldSuffix,$newSuffix)
$_ | Set-ADUser -server $server -UserPrincipalName $newUpn
}