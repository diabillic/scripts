<#
.SYNOPSIS
    Install the ConnectWise Automate agent.

.DESCRIPTION
    Installs the agent with the LabTech PowerShell module. The module is loaded from a file
    you supply, so nothing is downloaded and run from the internet by this script. Get
    LabTech.psm1 from the LabtechConsulting/LabTech-Powershell-Module repository on GitHub,
    read it, and put it in the same folder.

    The server password is read from a text file, because command lines are visible to every user of
    the computer. Never commit that file.

.PARAMETER Server
    Your Automate server, for example https://example.hostedrmm.com.

.PARAMETER LocationId
    The Automate location that the computer joins.

.PARAMETER ModulePath
    Your copy of LabTech.psm1.

.PARAMETER SecretPath
    Text file that holds the server password.

.INPUTS
    None.

.OUTPUTS
    None. The LabTech module writes its own messages.

.EXAMPLE
    .\CWAutomate-Install.ps1 -Server https://example.hostedrmm.com -LocationId 1 -WhatIf

    Checks the files and installs nothing.

.EXAMPLE
    .\CWAutomate-Install.ps1 -Server https://example.hostedrmm.com -LocationId 1

    Installs the agent with both files in the script's folder.

.EXAMPLE
    .\CWAutomate-Install.ps1 -Server https://example.hostedrmm.com -LocationId 1 -SecretPath D:\secure\automate.txt

    Reads the server password from somewhere else.

.NOTES
    Run it as SYSTEM or as an administrator. For Intune, put LabTech.psm1 and
    the secret file in the same Win32 package.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^https://[A-Za-z0-9.-]+$')]
    [string]$Server,

    [Parameter(Mandatory)]
    [ValidateRange(1, 2147483647)]
    [int]$LocationId,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ModulePath = (Join-Path -Path $PSScriptRoot -ChildPath 'LabTech.psm1'),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$SecretPath = (Join-Path -Path $PSScriptRoot -ChildPath 'automate-secret.txt')
)

Set-StrictMode -Version 3.0

foreach ($file in $ModulePath, $SecretPath) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "File not found: $file" }
}
$secret = "$(Get-Content -LiteralPath $SecretPath -TotalCount 1 -ErrorAction Stop)".Trim()
if (-not $secret) { throw "'$SecretPath' is empty." }

Import-Module -Name $ModulePath -ErrorAction Stop
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install the Automate agent for $Server")) {
    $installParams = @{
        Server         = $Server
        LocationID     = $LocationId
        ServerPassword = $secret
        Force          = $true
        ErrorAction    = 'Stop'
    }
    Install-LTService @installParams
}
