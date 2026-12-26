azcopy copy "C:\path\to\disk.vhd" "https://<storageaccount>.blob.core.windows.net/vhds/disk.vhd?<SAS-token>" --blob-type PageBlob

# Check if Azure CLI is installed
try {
    $azVersion = az --version 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "Azure CLI is already installed."
    } else {
        throw "Azure CLI not found"
    }
}
catch {
    Write-Host "Azure CLI not found. Installing..."

    # Detect OS architecture
    if ([Environment]::Is64BitOperatingSystem) {
        $installerUrl = "https://aka.ms/installazurecliwindowsx64"
    } else {
        $installerUrl = "https://aka.ms/installazurecliwindows"
    }

    $installerPath = "$env:TEMP\AzureCLI.msi"

    # Download installer
    Invoke-WebRequest -Uri $installerUrl -OutFile $installerPath

    # Run installer silently
    Start-Process msiexec.exe -Wait -ArgumentList "/I `"$installerPath`" /quiet /qn /norestart"

    # Cleanup
    Remove-Item $installerPath -Force

    Write-Host "Azure CLI installation complete. You may need to restart your shell."
}

Import-Module Az

###  Variables Start
subscription="subscriptionId" 
az account set -s $subscription 
resourceGroupName= 'myResourceGroupName'
diskName= 'myDiskName'
diskSize= '128'
vhdUri= 'https://contosostorageaccount1.blob.core.windows.net/vhds/contosoumd78620170425131836.vhd'
storageType= 'StandardSSD_LRS'
location= 'eastus'
osType = 'Windows'
hyperVGeneration = 'v2' #Acceptable values are either v1 or v2
###  Variables End

az disk create --resource-group $resourceGroupName --name $diskName --sku $storageType --location $location --size-gb $diskSize --source $vhdUri --hyper-v-generation $hyperVGeneration --os-type $osType