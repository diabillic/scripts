#Requires -Modules DFSR

<#
.SYNOPSIS
    Report whether DFS Replication on this server looks healthy.

.DESCRIPTION
    Counts the files DFS Replication is working on and lists the connections and replicated
    folders that aren't in the Normal state. Returns one object. Changes nothing.

    The count covers this server's current updates, not the backlog to each partner. Use
    dfs_check.ps1 for the backlog.

.PARAMETER MaximumActiveUpdate
    How many active updates are normal for this server. More than this counts as unhealthy.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\check_DFS.ps1

    Checks this server.

.EXAMPLE
    .\check_DFS.ps1 -MaximumActiveUpdate 500

    Allows more active updates on a busy file server.

.EXAMPLE
    if (-not (.\check_DFS.ps1).IsHealthy) { exit 1 }

    Returns exit code 1 to a monitoring tool when something is wrong.

.NOTES
    Requires the DFSR module and local administrator rights.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param(
    [Parameter()]
    [ValidateRange(0, 1000000)]
    [int]$MaximumActiveUpdate = 100
)

Set-StrictMode -Version 3.0

$updates = @(Get-DfsrState -ErrorAction Stop)
$connections = @(Get-DfsrConnection -ErrorAction Stop | Where-Object { $_.State -ne 'Normal' })
$folders = @(Get-DfsReplicatedFolder -ErrorAction Stop | Where-Object { $_.State -ne 'Normal' })

[pscustomobject]@{
    ComputerName     = $env:COMPUTERNAME
    IsHealthy        = $updates.Count -le $MaximumActiveUpdate -and -not $connections -and -not $folders
    ActiveUpdates    = $updates.Count
    FaultyConnection = @($connections | ForEach-Object { "$($_.SourceComputerName) -> $($_.DestinationComputerName)" })
    FaultyFolder     = @($folders | ForEach-Object { "$($_.GroupName)\$($_.FolderName)" })
}
