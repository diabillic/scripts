<#
.SYNOPSIS
    Remove the ConnectWise Automate agent.

.DESCRIPTION
    Removes the agent with the LabTech PowerShell module. The module is loaded from a file you
    supply, so nothing is downloaded and run from the internet by this script. Get
    LabTech.psm1 from the LabtechConsulting/LabTech-Powershell-Module repository on GitHub,
    read it, and put it in the same folder. The module fetches the uninstaller from your
    Automate server.

.PARAMETER Server
    Your Automate server, for example https://example.hostedrmm.com.

.PARAMETER ModulePath
    Your copy of LabTech.psm1.

.INPUTS
    None.

.OUTPUTS
    None. The LabTech module writes its own messages.

.EXAMPLE
    .\CWAutomate-Uninstall.ps1 -Server https://example.hostedrmm.com -WhatIf

    Removes nothing.

.EXAMPLE
    .\CWAutomate-Uninstall.ps1 -Server https://example.hostedrmm.com

    Removes the agent.

.EXAMPLE
    .\CWAutomate-Uninstall.ps1 -Server https://example.hostedrmm.com -ModulePath D:\modules\LabTech.psm1

    Loads the module from somewhere else.

.NOTES
    Run it as SYSTEM or as an administrator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^https://[A-Za-z0-9.-]+$')]
    [string]$Server,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ModulePath = (Join-Path -Path $PSScriptRoot -ChildPath 'LabTech.psm1')
)

Set-StrictMode -Version 3.0

if (-not (Test-Path -LiteralPath $ModulePath -PathType Leaf)) { throw "File not found: $ModulePath" }

Import-Module -Name $ModulePath -ErrorAction Stop
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Remove the Automate agent for $Server")) {
    Uninstall-LTService -Server $Server -Force -ErrorAction Stop
}
