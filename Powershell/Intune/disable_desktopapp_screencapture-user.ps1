<#
.SYNOPSIS
    Turn off programmatic screen capture for the signed-in user.

.DESCRIPTION
    Sets the Windows privacy setting for apps that capture the screen without asking
    (graphicsCaptureProgrammatic) to Deny for the signed-in user. Run it as that user.
    Returns the value that is set afterward.

    This covers apps that use the Windows.Graphics.Capture API. Print Screen and desktop
    programs that use older capture methods still work.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\disable_desktopapp_screencapture-user.ps1 -WhatIf

    Shows what would change.

.EXAMPLE
    .\disable_desktopapp_screencapture-user.ps1

    Turns it off.

.EXAMPLE
    (.\disable_desktopapp_screencapture-user.ps1).Value

    Returns Deny when the setting is in place.

.NOTES
    Runs without prompts, so it works as an Intune platform script.
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType([pscustomobject])]
param()

Set-StrictMode -Version 3.0

$consentStore = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore'
$path = Join-Path -Path $consentStore -ChildPath 'graphicsCaptureProgrammatic'

if ($PSCmdlet.ShouldProcess($path, 'Set Value to Deny')) {
    if (-not (Test-Path -LiteralPath $path)) {
        $null = New-Item -Path $path -Force -ErrorAction Stop
    }
    Set-ItemProperty -LiteralPath $path -Name 'Value' -Value 'Deny' -ErrorAction Stop
}

$current = Get-ItemProperty -LiteralPath $path -Name 'Value' -ErrorAction SilentlyContinue
[pscustomobject]@{
    Path  = $path
    Value = if ($current) { $current.Value } else { $null }
}
