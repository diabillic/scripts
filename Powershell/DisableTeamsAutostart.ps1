<#
.SYNOPSIS
    Stop the new Teams from starting when the user signs in.

.DESCRIPTION
    Turns off the Teams startup entry for the signed-in user, the same as switching it off
    under Settings > Apps > Startup. Only the user can turn it back on. If policy controls the
    entry, or Teams has never been opened, it changes nothing and says so. Returns one object.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\DisableTeamsAutostart.ps1

    Turns off the startup entry.

.EXAMPLE
    .\DisableTeamsAutostart.ps1 -WhatIf

    Shows the current state without changing it.

.EXAMPLE
    (.\DisableTeamsAutostart.ps1).State

    Returns only the resulting state.

.NOTES
    Run it as the user, not as SYSTEM or another administrator. It works from a sign-in
    script or an Intune script that runs with the user's credentials.
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType([pscustomobject])]
param()

Set-StrictMode -Version 3.0

# Microsoft documents this key and its values for Teams in virtual desktops. It's the same everywhere.
$key = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\MSTeams_8wekyb3d8bbwe\TeamsTfwStartupTask'
$stateNames = @{ 0 = 'Disabled'; 1 = 'DisabledByUser'; 2 = 'Enabled'; 3 = 'DisabledByPolicy'; 4 = 'EnabledByPolicy' }

if (-not (Test-Path -LiteralPath $key)) {
    return [pscustomobject]@{ State = 'NotRegistered'; Changed = $false }
}
$before = [int](Get-ItemPropertyValue -LiteralPath $key -Name State -ErrorAction Stop)
$changed = $false

if ($before -eq 4) {
    Write-Warning -Message 'Policy turns Teams startup on, so it has to be changed there.'
} elseif ($before -eq 2 -and $PSCmdlet.ShouldProcess('Microsoft Teams startup entry', 'Turn off')) {
    Set-ItemProperty -LiteralPath $key -Name State -Value 1 -Confirm:$false -ErrorAction Stop
    $changed = $true
}

$after = [int](Get-ItemPropertyValue -LiteralPath $key -Name State -ErrorAction Stop)
[pscustomobject]@{
    State   = if ($stateNames.ContainsKey($after)) { $stateNames[$after] } else { "Unknown ($after)" }
    Changed = $changed
}
