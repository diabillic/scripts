#========================================
# CONFIGURATION
#========================================

# SOURCE (Tenant A)
$sourceTenantId       = "00000000-0000-0000-0000-000000000001"
$sourceSubscriptionId = "00000000-0000-0000-0000-000000000002"
$sourceResourceGroup  = "rg-source"
$sourceDiskName       = "disk-source-01"

# DESTINATION (Tenant B)
$destTenantId         = "00000000-0000-0000-0000-000000000003"
$destSubscriptionId   = "00000000-0000-0000-0000-000000000004"
$destResourceGroup    = "rg-compute"
$destDiskName         = "disk-destination-01"
$destLocation         = "eastus"

# Staging Storage (can be in either tenant — dest tenant recommended)
$stagingStorageRG       = "rg-storage"
$stagingStorageAccount  = "ststaging$(Get-Random -Max 9999)"  # must be unique
$stagingContainer       = "diskexport"
$vhdBlobName            = "$sourceDiskName.vhd"
$sasDuration            = 7200  # seconds (2 hours — increase for large disks)

#========================================
# STEP 1: SOURCE — Generate Disk SAS URL
#========================================

Write-Host "Connecting to SOURCE tenant..." -ForegroundColor Cyan
Connect-AzAccount -TenantId $sourceTenantId
Set-AzContext -SubscriptionId $sourceSubscriptionId

$sourceContext = Get-AzContext
$sourceDisk = Get-AzDisk -ResourceGroupName $sourceResourceGroup -DiskName $sourceDiskName

$sas = Grant-AzDiskAccess `
    -ResourceGroupName $sourceResourceGroup `
    -DiskName $sourceDiskName `
    -DurationInSecond $sasDuration `
    -Access Read

$diskSasUrl = $sas.AccessSAS
Write-Host "Disk SAS URL obtained." -ForegroundColor Green

#========================================
# STEP 2: DEST — Create staging storage & generate blob SAS
#========================================

Write-Host "Connecting to DESTINATION tenant..." -ForegroundColor Cyan
Connect-AzAccount -TenantId $destTenantId
Set-AzContext -SubscriptionId $destSubscriptionId

# Create resource group if needed
if (-not (Get-AzResourceGroup -Name $stagingStorageRG -ErrorAction SilentlyContinue)) {
    New-AzResourceGroup -Name $stagingStorageRG -Location $destLocation
}

# Create staging storage account
Write-Host "Creating staging storage account..." -ForegroundColor Cyan
$storageAccount = New-AzStorageAccount `
    -ResourceGroupName $stagingStorageRG `
    -Name $stagingStorageAccount `
    -Location $destLocation `
    -SkuName Standard_LRS `
    -Kind StorageV2

$destContext = Get-AzContext
$storageCtx = $storageAccount.Context

# Create container
New-AzStorageContainer -Name $stagingContainer -Context $storageCtx -Permission Off

# Generate a writable SAS token for the blob destination
$blobSasToken = New-AzStorageBlobSASToken `
    -Container $stagingContainer `
    -Blob $vhdBlobName `
    -Permission rw `
    -ExpiryTime (Get-Date).AddSeconds($sasDuration) `
    -Context $storageCtx `
    -FullUri

Write-Host "Blob SAS URL generated." -ForegroundColor Green

#========================================
# STEP 3: AzCopy — Copy disk SAS → Blob
#========================================

Write-Host "Copying disk to staging blob via AzCopy (this may take a while)..." -ForegroundColor Cyan

# Make sure azcopy is installed: https://aka.ms/downloadazcopy-v10
azcopy copy $diskSasUrl $blobSasToken --blob-type PageBlob

Write-Host "AzCopy completed." -ForegroundColor Green

#========================================
# STEP 4: DEST — Import disk from blob URI (no SAS — use storage account ID)
#========================================

# Get the plain blob URI (without SAS token)
$storageAccountId = $storageAccount.Id
$blobUri = "https://$stagingStorageAccount.blob.core.windows.net/$stagingContainer/$vhdBlobName"

# Ensure destination RG exists
if (-not (Get-AzResourceGroup -Name $destResourceGroup -ErrorAction SilentlyContinue)) {
    New-AzResourceGroup -Name $destResourceGroup -Location $destLocation
}

Write-Host "Creating managed disk from blob..." -ForegroundColor Cyan
$diskConfig = New-AzDiskConfig `
    -Location $destLocation `
    -CreateOption Import `
    -SourceUri $blobUri `
    -StorageAccountId $storageAccountId `
    -DiskSizeGB $sourceDisk.DiskSizeGB `
    -AccountType $sourceDisk.Sku.Name

$newDisk = New-AzDisk `
    -ResourceGroupName $destResourceGroup `
    -DiskName $destDiskName `
    -Disk $diskConfig

Write-Host "Disk '$destDiskName' created successfully!" -ForegroundColor Green
Write-Host "Disk ID: $($newDisk.Id)"

#========================================
# STEP 5: CLEANUP — Revoke SAS & delete staging storage
#========================================

Write-Host "Revoking source disk SAS..." -ForegroundColor Cyan
Set-AzContext -Context $sourceContext | Out-Null
Revoke-AzDiskAccess -ResourceGroupName $sourceResourceGroup -DiskName $sourceDiskName

Write-Host "Deleting staging storage account..." -ForegroundColor Cyan
Set-AzContext -Context $destContext | Out-Null
Remove-AzStorageAccount -ResourceGroupName $stagingStorageRG -Name $stagingStorageAccount -Force

Write-Host "All done!" -ForegroundColor Green