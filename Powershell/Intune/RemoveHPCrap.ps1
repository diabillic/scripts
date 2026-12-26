$x64items = Get-Item -Path HKLM:\SOFTWARE\Microsoft\WINDOWS\CurrentVersion\Uninstall\*
$x86items = Get-Item -Path HKLM:\SOFTWARE\WOW6432NODE\Microsoft\WINDOWS\CurrentVersion\Uninstall\*
$AllRegitems = $x86items + $x64items

# For each to grab all uninstall strings for installs with MsiExec.exe /x uninstall strings and a publisher like HP

$FormattedAllRegitems = Foreach ($AllRegitem in $AllRegitems.Name)

{ Get-RegistryKey -Key $AllRegItem | Where-Object {$_.UninstallString -like "MsiExec.exe /X*" -and $_.Publisher -like "HP*"} | Select-Object -Property DisplayName, Publisher, UninstallString }

# Gather all Appxpackages from HP exect HP System information

$AppXPackages = Get-AppxPackage -AllUsers -Publisher "CN=ED346674-0FA1-4272-85CE-3187C9C86E26" -ErrorAction SilentlyContinue | Where-Object {$_.Name -notlike "*HPSystemInformation*"} | Select-Object -Property Name, PackageFullName

# Removal of all HP MSIs which were gathered if any exist, ignoring restart codes

If ($null -ne $FormattedAllRegitems)

{

Write-Log -Message "HP MSIs have been found and will not be removed." -Source "HP MSIs found"

Foreach ($FormattedAllRegitem in $FormattedAllRegitems)
  {
Write-Log -Message "$($FormattedAllRegItem.DisplayName) has been found and will now be removed." -Source "MSI Uninstall - $($FormattedAllRegitem.DisplayName)"
Execute-MSI -Action Uninstall -Path $FormattedAllRegitem.UninstallString.Replace("MsiExec.exe /X","") -IgnoreExitCodes 1603
Write-Log -Message "$($FormattedAllRegItem.DisplayName) MSI Uninstall has now completed." -Source "MSI Uninstall - $($FormattedAllRegitem.DisplayName)"`
}

}

Else

{Write-Log -Message "No HP MSIs found" -Source "HP MSIs not found"}

# Removal of all HP Appx Packages which were gathered if any exist

If ($null -ne $AppxPackages)
{

Write-Log -Message "HP Appx Packages have been found." -Source "HP Appx Packages found"

Foreach ($AppxPackage in $AppxPackages)
{

Write-Log -Message "$($AppxPackage.Name) - Appx Package has been found and will now be removed." -Source "Appx Uninstall - $($AppxPackage.Name)"
Remove-AppxPackage -Package $AppxPackage.PackageFullName -Confirm:$false -AllUsers
Write-Log -Message "$($AppxPackage.Name) - Appx Package removal has now completed." -Source "Appx Uninstall - $($AppxPackage.Name)"
}
}

Else

{Write-Log -Message "HP Appx Packages have not been found." -Source "HP Appx Packages not found"}