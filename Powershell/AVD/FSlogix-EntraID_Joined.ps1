# add to fslogix profile - "AccessNetworkAsComputerObject"=dword:1
# add secure variables StorageAccount and StorageKey

$storageaccount="$($SecureVars.StorageAccount)"
$storageaccountFQDN="$storageaccount.file.core.windows.net"
$storagekey="$($SecureVars.StorageKey)"

cmdkey.exe /add:$storageaccountFQDN /user:localhost\$storageaccount /pass:$storagekey

# Check if the key exists
if (-not(Test-Path "HKLM:\Software\Policies\Microsoft\AzureADAccount")) {
    # Create the key if it doesn't exist
    New-Item -Path "HKLM:\Software\Policies\Microsoft\AzureADAccount" -Force
}

# Add or modify the property
New-ItemProperty -Path "HKLM:\Software\Policies\Microsoft\AzureADAccount" -Name "LoadCredKeyFromProfile" -Value 1 -Type DWord -Force

# Disable Credential Guard Windows 11 22H2+
New-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard" -Name "LsaCfgFlags" -Value 0 -Type DWord -Force