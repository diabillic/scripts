# Define variables for FSLogix ODFC registry keys
$ODFCRegPath = "HKLM:\SOFTWARE\Policies\FSLogix\ODFC"
$VHDLocations = "\\storageaccount.file.core.windows.net\odfc"

# Create FSLogix ODFC registry keys
New-Item -Path "HKLM:\SOFTWARE\Policies\FSLogix\" -Name "ODFC"
New-ItemProperty -Path $ODFCRegPath -Name "Enabled" -Value 1 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "FlipFlopProfileDirectoryName" -Value 1 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "IncludeTeams" -Value 1 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "PreventLoginWithFailure" -Value 1 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "PreventLoginWithTempProfile" -Value 1 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "RemoveOrphanedOSTFilesOnLogoff" -Value 1 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "SizeInMBs" -Value 100000 -PropertyType DWORD -Force
New-ItemProperty -Path $ODFCRegPath -Name "VHDLocations" -Value $VHDLocations -PropertyType String -Force
New-ItemProperty -Path $ODFCRegPath -Name "VolumeType" -Value "vhdx" -PropertyType String -Force