#Requires -Modules Az.Accounts, Az.Compute

<#
.SYNOPSIS
    Upload a local VHD to Azure as a managed disk.

.DESCRIPTION
    Uploads the file straight into a new managed disk with Add-AzVhd. You don't need a
    storage account, AzCopy or the Azure CLI. The original file isn't changed. Stops if a
    disk with that name already exists.

.PARAMETER Path
    The local .vhd or .vhdx file. Add-AzVhd uses Hyper-V to convert a .vhdx or dynamic disk,
    so a fixed .vhd is the only kind that works without it.

.PARAMETER ResourceGroupName
    Resource group for the new disk. It must exist.

.PARAMETER DiskName
    Name of the new disk.

.PARAMETER Location
    Azure region, for example eastus.

.PARAMETER SkuName
    Disk type.

.PARAMETER OsType
    Operating system on the disk. Leave it out for a data disk.

.PARAMETER HyperVGeneration
    Must match the machine the disk came from. V2 machines start with UEFI.

.INPUTS
    None.

.OUTPUTS
    Microsoft.Azure.Commands.Compute.Automation.Models.PSDisk

.EXAMPLE
    .\convert_vhd_to_managed.ps1 -Path C:\vm\os.vhd -ResourceGroupName rg-disks -DiskName disk-os-01 -Location eastus -OsType Windows -WhatIf

    Checks the settings and uploads nothing.

.EXAMPLE
    .\convert_vhd_to_managed.ps1 -Path C:\vm\os.vhd -ResourceGroupName rg-disks -DiskName disk-os-01 -Location eastus -OsType Windows

    Uploads an operating system disk.

.EXAMPLE
    .\convert_vhd_to_managed.ps1 -Path C:\vm\data.vhd -ResourceGroupName rg-disks -DiskName disk-data-01 -Location eastus -SkuName Premium_LRS

    Uploads a data disk to premium storage.

.NOTES
    Requires Az.Accounts and Az.Compute, and Contributor on the resource group. Connect first
    with Connect-AzAccount and pick the subscription with Set-AzContext.
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType('Microsoft.Azure.Commands.Compute.Automation.Models.PSDisk')]
param(
    [Parameter(Mandatory)]
    [ValidateScript({
            if (-not (Test-Path -LiteralPath $_ -PathType Leaf)) { throw "File not found: $_" }
            if ($_ -notmatch '\.vhdx?$') { throw "Not a .vhd or .vhdx file: $_" }
            $true
        })]
    [string]$Path,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName,

    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$')]
    [string]$DiskName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Location,

    [Parameter()]
    [ValidateSet('Standard_LRS', 'StandardSSD_LRS', 'Premium_LRS')]
    [string]$SkuName = 'StandardSSD_LRS',

    [Parameter()]
    [ValidateSet('Windows', 'Linux')]
    [string]$OsType,

    [Parameter()]
    [ValidateSet('V1', 'V2')]
    [string]$HyperVGeneration = 'V2'
)

Set-StrictMode -Version 3.0

$context = Get-AzContext
if (-not $context) { throw 'Not signed in to Azure. Run Connect-AzAccount first.' }

$disk = @{ ResourceGroupName = $ResourceGroupName; DiskName = $DiskName }
if (Get-AzDisk @disk -ErrorAction SilentlyContinue) {
    throw "Disk '$DiskName' already exists in '$ResourceGroupName'."
}

$uploadParams = $disk + @{
    LocalFilePath        = (Resolve-Path -LiteralPath $Path).ProviderPath
    Location             = $Location
    DiskSku              = $SkuName
    DiskHyperVGeneration = $HyperVGeneration
    ErrorAction          = 'Stop'
}
if ($OsType) { $uploadParams['DiskOsType'] = $OsType }

if ($PSCmdlet.ShouldProcess("$ResourceGroupName/$DiskName in '$($context.Subscription.Name)'", "Upload $Path")) {
    $null = Add-AzVhd @uploadParams
    Get-AzDisk @disk -ErrorAction Stop
}
