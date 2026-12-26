$InstallerToken = 'YOUR_INSTALLER_TOKEN'
$LocationID = 1
iex (new-object Net.WebClient).DownloadString('https://bit.ly/LTPoSh'); Install-LTService -Server 'https://example.hostedrmm.com' -LocationID $LocationID -InstallerToken $InstallerToken -Force