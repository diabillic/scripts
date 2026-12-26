# export CA policies, intune policies and create intune policy docs

set-executionpolicy -executionpolicy bypass
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Install-Module -Name Microsoft.Graph.Intune
import-module Microsoft.Graph.Intune
Connect-MSGraph -AdminConsent

# Install IntuneBackupAndRestore from PS Gallery
Install-Module -Name IntuneBackupAndRestore
Import-Module IntuneBackupAndRestore

# start full backup of intune config
Start-IntuneBackup -Path C:\temp\IntuneBackup

# install psword and intune docs module
Install-Module PSWord -AllowClobber
Install-Module IntuneDocumentation

# create intune doc
Invoke-IntuneDocumentation -FullDocumentationPath c:\temp\IntuneDoc.docx

#export CA policies
$clientCreds = New-IntuneDocumentationAppRegistration -TokenLifetimeDays 5
Invoke-ConditionalAccessDocumentation -FullDocumentationPath c:\temp\CADoc.docx -ClientId $clientCreds.ClientId -Tenant $clientCreds.TenantId -ClientSecret $clientCreds.ClientSecret
