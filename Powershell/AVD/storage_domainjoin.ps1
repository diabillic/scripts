$SubscriptionId = ''
$ResourceGroupName = ''
$StorageAccountName = ''
$FileShareName = ''
$StorageAccountKey = ''
$OrganizationUnit = 'OU=,DC=,DC='
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$ErrorActionPreference = 'stop'

function EnsureModuleInstalled($moduleName, $version) {
    Write-Host 'Check if' $moduleName 'is installed'
    $module = Get-InstalledModule $moduleName -ErrorAction Ignore -RequiredVersion $version
    if ($null -eq $module) {
        Write-Host 'Install' $moduleName
        Install-Module $moduleName -RequiredVersion $version -SkipPublisherCheck
        Write-Host $moduleName 'successfully installed' 
    } else {
        Write-Host $moduleName 'is installed'
              }
}

Set-ExecutionPolicy -ExecutionPolicy Unrestricted -Scope LocalMachine
.\CopyToPSPath.ps1 
Import-Module -Name AzFilesHybrid
EnsureModuleInstalled -moduleName "Az"
Import-Module Az

Connect-AzAccount -Subscription 
Select-AzSubscription -SubscriptionId $SubscriptionId 

Write-Host 'Create logon account in AD for storage account'
   Join-AzStorageAccount `
        -ResourceGroupName $ResourceGroupName `
        -StorageAccountName $StorageAccountName `
        -DomainAccountType "ComputerAccount" `
        -OrganizationalUnitDistinguishedName $OrganizationUnit `

Write-Host 'Get the target storage account'
$storageaccount = Get-AzStorageAccount `
        -ResourceGroupName $ResourceGroupName `
        -Name $StorageAccountName

$isConfiguredDirectoryServiceOptions = $storageAccount.AzureFilesIdentityBasedAuth.DirectoryServiceOptions -notlike $null
$isConfiguredActiveDirectoryProperties = $storageAccount.AzureFilesIdentityBasedAuth.ActiveDirectoryProperties -notlike $null
if ($isConfiguredDirectoryServiceOptions -and $isConfiguredActiveDirectoryProperties) {
    Write-Host 'Storage account joined to AD'
} else {
    Write-Host 'Something went wrong'
}

#Mount file share

$netUsePath = '\\' + $StorageAccountName + '.file.core.windows.net\' + $FileShareName
$netUseUser = '/user:Azure\' + $StorageAccountName
$netUsePassword = $StorageAccountKey
net use Z: $netUsePath $netUseUser $netUsePassword
icacls Z: /grant `"Authenticated Users`":F

#No changes to Administrators or SYSTEM, since these are already Full Control and inherit to subfolders/files

#Remove the default Read permissions granted to Users (because this inherits to subfolders/files)
icacls Z: /remove:g "Users"
#Remove default Full Control permissions granted to CREATOR OWNER (because this inherits to subfolders/files)
icacls Z: /remove:g "CREATOR OWNER"
#Grant Users Modify to 'this folder only'
icacls Z: --% /grant "Users":(NP)(M)
#Grant CREATOR OWNER FUll Control to 'subfolders and files only'
icacls Z: --% /grant "CREATOR OWNER":(OI)(CI)(IO)(F)