<#
.SYNOPSIS
    Report the DFS Replication backlog between this server and its partners.

.DESCRIPTION
    Runs dfsrdiag for every enabled connection and replicated folder on this server and
    returns one object for each. A check that fails is reported as Error, not as an empty
    backlog. Changes nothing.

.PARAMETER ErrorThreshold
    Backlogs at or above this size are reported as Error. Smaller ones are Warning.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\dfs_check.ps1

    Lists every connection and its backlog.

.EXAMPLE
    .\dfs_check.ps1 | Where-Object Status -ne 'OK'

    Shows only the connections that need attention.

.EXAMPLE
    .\dfs_check.ps1 -ErrorThreshold 100 | Group-Object -Property Status -NoElement

    Counts the results, with a higher limit for a busy server.

.NOTES
    Run it on a DFS Replication member, as an administrator. Needs dfsrdiag.exe, which comes
    with the DFS management tools.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param(
    [Parameter()]
    [ValidateRange(1, 1000000)]
    [int]$ErrorThreshold = 10
)

Set-StrictMode -Version 3.0

$cim = @{ Namespace = 'root/MicrosoftDFS'; ErrorAction = 'Stop' }
$groups = @(Get-CimInstance @cim -ClassName DfsrReplicationGroupConfig)
$allFolders = @(Get-CimInstance @cim -ClassName DfsrReplicatedFolderConfig)
$allConnections = @(Get-CimInstance @cim -ClassName DfsrConnectionConfig)

foreach ($group in $groups) {
    $folders = @($allFolders | Where-Object ReplicationGroupGuid -EQ $group.ReplicationGroupGuid)
    $connections = @($allConnections |
            Where-Object { $_.ReplicationGroupGuid -eq $group.ReplicationGroupGuid -and $_.Enabled })

    foreach ($connection in $connections) {
        if ($connection.Inbound) {
            $sendingMember = $connection.PartnerName
            $receivingMember = $env:COMPUTERNAME
        } else {
            $sendingMember = $env:COMPUTERNAME
            $receivingMember = $connection.PartnerName
        }

        foreach ($folder in $folders) {
            $arguments = @(
                'Backlog'
                "/RGName:$($group.ReplicationGroupName)"
                "/RFName:$($folder.ReplicatedFolderName)"
                "/SendingMember:$sendingMember"
                "/ReceivingMember:$receivingMember"
            )
            $text = @(& dfsrdiag.exe $arguments 2>&1 | ForEach-Object { "$_" })
            $succeeded = $LASTEXITCODE -eq 0
            $count = $null

            if ($text -match 'Backlog File Count:\s*\d+') {
                $line = @($text -match 'Backlog File Count:\s*\d+')[0]
                $count = [int]($line -replace '^.*Backlog File Count:\s*(\d+).*$', '$1')
            } elseif ($succeeded -and $text -match 'No Backlog') {
                $count = 0
            } else {
                Write-Warning -Message "dfsrdiag gave no backlog for $sendingMember -> ${receivingMember}: $($text -join ' ')"
            }

            $status = if ($null -eq $count -or $count -ge $ErrorThreshold) {
                'Error'
            } elseif ($count -gt 0) {
                'Warning'
            } else {
                'OK'
            }

            [pscustomobject]@{
                ReplicationGroup = $group.ReplicationGroupName
                Folder           = $folder.ReplicatedFolderName
                Sender           = $sendingMember
                Receiver         = $receivingMember
                Backlog          = $count
                Status           = $status
            }
        }
    }
}
