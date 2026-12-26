#Requires -Modules Microsoft.Graph.Authentication

<#
.SYNOPSIS
    Ask every Windows device in Intune to sync now.

.DESCRIPTION
    Sends the same request as the Sync button in the Intune admin center to each Windows
    device. A device that's off picks it up when it's next online. Returns one object per
    device.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\force_device_sync.ps1 -WhatIf

    Lists the devices without sending anything.

.EXAMPLE
    .\force_device_sync.ps1

    Sends the request to every Windows device.

.EXAMPLE
    .\force_device_sync.ps1 | Where-Object Action -EQ 'Failed'

    Sends the requests and shows only the devices that couldn't be asked.

.NOTES
    Requires Microsoft.Graph.Authentication. Connect first:
    Connect-MgGraph -Scopes DeviceManagementManagedDevices.Read.All, DeviceManagementManagedDevices.PrivilegedOperations.All
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType([pscustomobject])]
param()

Set-StrictMode -Version 3.0

if (-not (Get-MgContext)) {
    throw 'Not connected to Microsoft Graph. Run: Connect-MgGraph -Scopes DeviceManagementManagedDevices.Read.All, DeviceManagementManagedDevices.PrivilegedOperations.All'
}
$baseUri = 'https://graph.microsoft.com/v1.0/deviceManagement/managedDevices'

$devices = @(
    $uri = $baseUri + '?$filter=operatingSystem%20eq%20''Windows''&$select=id,deviceName,userPrincipalName,lastSyncDateTime'
    while ($uri) {
        $page = Invoke-MgGraphRequest -Method GET -Uri $uri -ErrorAction Stop
        $page['value']
        $uri = $page['@odata.nextLink']
    }
)

foreach ($device in $devices) {
    $action = 'Skipped'
    if ($PSCmdlet.ShouldProcess($device['deviceName'], 'Sync with Intune')) {
        try {
            $null = Invoke-MgGraphRequest -Method POST -Uri "$baseUri/$($device['id'])/syncDevice" -ErrorAction Stop
            $action = 'Requested'
        } catch {
            $PSCmdlet.WriteError($_)
            $action = 'Failed'
        }
    }
    [pscustomobject]@{
        DeviceName        = $device['deviceName']
        UserPrincipalName = $device['userPrincipalName']
        LastSync          = $device['lastSyncDateTime']
        Action            = $action
    }
}
