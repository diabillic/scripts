<#
.SYNOPSIS
    Clear the new Teams cache for the signed-in user.

.DESCRIPTION
    Closes Teams and deletes its local cache. Chats and files are in the cloud and aren't
    affected, but diagnostic logs are deleted, so save those first if you're reporting a
    problem. Backgrounds the person uploaded are kept. The next start of Teams takes longer.
    Returns one object with what was deleted.

.PARAMETER IncludeBackgrounds
    Also delete backgrounds the person uploaded.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\clearteamscache.ps1

    Closes Teams and clears the cache.

.EXAMPLE
    .\clearteamscache.ps1 -WhatIf

    Lists what would be deleted and leaves Teams open.

.EXAMPLE
    .\clearteamscache.ps1 -IncludeBackgrounds

    Clears everything, including uploaded backgrounds.

.NOTES
    Run it as the user whose cache you want to clear, not as an administrator.
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType([pscustomobject])]
param(
    [Parameter()]
    [switch]$IncludeBackgrounds
)

Set-StrictMode -Version 3.0

if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA is not set, so the Teams folder is unknown.' }
$cache = Join-Path -Path $env:LOCALAPPDATA -ChildPath 'Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams'
if (-not (Test-Path -LiteralPath $cache)) {
    return [pscustomobject]@{ Path = $cache; Deleted = 0; Remaining = 0; Status = 'NoCache' }
}

$session = (Get-Process -Id $PID).SessionId
$teams = @(Get-Process -Name ms-teams -ErrorAction SilentlyContinue | Where-Object SessionId -EQ $session)
if ($teams -and $PSCmdlet.ShouldProcess('Microsoft Teams', 'Close')) {
    $teams | Stop-Process -Force -Confirm:$false -ErrorAction SilentlyContinue
    $teams | Wait-Process -Timeout 15 -ErrorAction SilentlyContinue
}

$items = @(Get-ChildItem -LiteralPath $cache -Force | Where-Object { $IncludeBackgrounds -or $_.Name -ne 'Backgrounds' })
foreach ($item in $items) {
    if ($PSCmdlet.ShouldProcess($item.FullName, 'Delete')) {
        # Teams' helper processes can hold files for a moment after it closes.
        foreach ($attempt in 1..5) {
            Remove-Item -LiteralPath $item.FullName -Recurse -Force -Confirm:$false -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $item.FullName)) { break }
            Write-Verbose -Message "Attempt ${attempt}: $($item.Name) is still in use."
            Start-Sleep -Milliseconds 500
        }
    }
}

$remaining = @($items | Where-Object { Test-Path -LiteralPath $_.FullName }).Count
[pscustomobject]@{
    Path      = $cache
    Deleted   = $items.Count - $remaining
    Remaining = $remaining
    Status    = if ($WhatIfPreference) { 'Skipped' } elseif ($remaining) { 'Incomplete' } else { 'Cleared' }
}
