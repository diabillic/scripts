
# Set the location where to store the WVD files for the profiles
$FSLogixProfilelocation = "\\storageaccount.file.core.windows.net\profiles"

# Define inclusion and excludion groups for profile redirection
$FSLogixProfileExcludelist = @("somedomain\Domain Admins")

# Specify if "everyone" should be removed from the FSLogix Include group
$RemoveEveryoneFromIncludelist = $true

#
# Define regwrite function
#

Function RegWrite{

    Param ($RegPath, $RegName, $RegValue, $RegType)
    
    If (-NOT (Test-Path $RegPath)) { 

        New-Item -Path $RegPath -Force | Out-Null 

    }

    New-ItemProperty -Path $RegPath -Name $RegName -Value $RegValue -PropertyType $RegType -Force | Out-Null  

}

# 0: Profile Containers disabled. 1: Profile Containers enabled
RegWrite "HKLM:\Software\FSLogix\Profiles" Enabled 1 DWORD

# A list of file system locations to search for the user's profile VHD(X) file. If one isn't found, one will be created in the first listed location.
RegWrite "HKLM:\Software\FSLogix\Profiles" VHDLocations $FSLogixProfilelocation String

# 0: no deletion. 1: delete local profile if exists and matches the profile being loaded from VHD.
RegWrite "HKLM:\Software\FSLogix\Profiles" DeleteLocalProfileWhenVHDShouldApply 1 DWORD

# When set to '1' the SID folder is created as "%username%%sid%" instead of the default "%sid%%username%"
RegWrite "HKLM:\Software\FSLogix\Profiles" FlipFlopProfileDirectoryName 0 DWORD

# If set to 1 Profile Container will load FRXShell if there's a failure attaching to, or using an existing profile VHD(X).
RegWrite "HKLM:\Software\FSLogix\Profiles" PreventLoginWithFailure 0 DWORD

# If set to 1 Profile Container will load FRXShell if it's determined a temp profile has been created
RegWrite "HKLM:\Software\FSLogix\Profiles" PreventLoginWithTempProfile 1 DWORD

# Set the disk type (VHD or VHDX)
RegWrite "HKLM:\Software\FSLogix\Profiles" VolumeType VHDX String

# VHD(X)s will be dynamically allocated (VHD(X) file size will grow as data is added to the VHD(X)). If set to 0, VHD(X)s that are auto-created will be fully allocated. 
RegWrite "HKLM:\Software\FSLogix\Profiles" IsDynamic 1 DWORD

# Specify the size for auto-created VHD(X) files. Default is 30,000 (30 GBs).
RegWrite "HKLM:\Software\FSLogix\Profiles" SizeInMBs 1500 DWORD

# Exclude groups from FSLogix profile exclude list
If ( $FSLogixProfileExcludelist ) {

    Foreach ( $Exclusion in $FSLogixProfileExcludelist ) {

        Add-LocalGroupMember -Group "FSLogix Profile Exclude List" -Member $Exclusion

    }

}

# Add groups to FSLogix profile include list
If ( $FSLogixProfileIncludelist ) {

    Foreach ( $Inclusion in $FSLogixProfileIncludelist ) {

        Add-LocalGroupMember -Group "FSLogix Profile Include List" -Member $Inclusion

    }

}

# Remove the evenryone group from the FSLogix include group (if specified)
If ( $RemoveEveryoneFromIncludelist ) {
    
    Remove-LocalGroupMember -Group "FSLogix Profile Include List" -Member "Everyone"

}

Cleanup