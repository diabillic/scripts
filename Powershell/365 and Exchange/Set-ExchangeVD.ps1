<#
.SYNOPSIS
    Point an Exchange server's web URLs at one name.

.DESCRIPTION
    Sets the internal and external URLs of the ECP, EWS, MAPI, ActiveSync, OAB, OWA and
    PowerShell virtual directories, the Outlook Anywhere host names and the Autodiscover
    address. This changes how clients connect, so check DNS and the certificate first.
    Returns one object per setting. Run it in the Exchange Management Shell.

.PARAMETER Server
    The Exchange server to change.

.PARAMETER HostName
    The name clients use, for example mail.contoso.com. The certificate must cover it.

.PARAMETER AutodiscoverHostName
    The Autodiscover name, for example autodiscover.contoso.com.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\Set-ExchangeVD.ps1 -Server EXCHANGE01 -HostName mail.contoso.com -AutodiscoverHostName autodiscover.contoso.com -WhatIf

    Shows each URL that would be set.

.EXAMPLE
    .\Set-ExchangeVD.ps1 -Server EXCHANGE01 -HostName mail.contoso.com -AutodiscoverHostName autodiscover.contoso.com

    Asks before each change.

.EXAMPLE
    .\Set-ExchangeVD.ps1 -Server EXCHANGE01 -HostName mail.contoso.com -AutodiscoverHostName mail.contoso.com -Confirm:$false

    Changes everything without asking and uses one name for Autodiscover too.

.NOTES
    Requires the Organization Management role group. Was named Get-ExchangeVD.ps1, although it
    always changed settings.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Server,

    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$HostName,

    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$AutodiscoverHostName
)

Set-StrictMode -Version 3.0

$directories = [ordered]@{
    EcpVirtualDirectory         = 'ecp'
    WebServicesVirtualDirectory = 'EWS/Exchange.asmx'
    MapiVirtualDirectory        = 'mapi'
    ActiveSyncVirtualDirectory  = 'Microsoft-Server-ActiveSync'
    OabVirtualDirectory         = 'OAB'
    OwaVirtualDirectory         = 'owa'
    PowerShellVirtualDirectory  = 'powershell'
}

$steps = @(
    @{
        Get    = 'Get-ClientAccessServer'
        Find   = @{ Identity = $Server }
        Set    = 'Set-ClientAccessServer'
        Change = @{ AutoDiscoverServiceInternalUri = "https://$AutodiscoverHostName/Autodiscover/Autodiscover.xml" }
    }
    foreach ($name in $directories.Keys) {
        $url = "https://$HostName/$($directories[$name])"
        @{
            Get    = "Get-$name"
            Find   = @{ Server = $Server }
            Set    = "Set-$name"
            Change = @{ ExternalUrl = $url; InternalUrl = $url }
        }
    }
    @{
        Get    = 'Get-OutlookAnywhere'
        Find   = @{ Server = $Server }
        Set    = 'Set-OutlookAnywhere'
        Change = @{
            ExternalHostname            = $HostName
            InternalHostname            = $HostName
            ExternalClientsRequireSsl   = $true
            InternalClientsRequireSsl   = $true
            DefaultAuthenticationMethod = 'Negotiate'
        }
    }
)

foreach ($step in $steps) {
    $find = $step.Find
    $change = $step.Change
    $summary = @($change.Keys | Sort-Object | ForEach-Object { "$_=$($change[$_])" }) -join '; '
    $status = 'Skipped'
    try {
        $current = & $step.Get @find -ErrorAction Stop
        if ($PSCmdlet.ShouldProcess($Server, "$($step.Set) $summary")) {
            $current | & $step.Set @change -Confirm:$false -ErrorAction Stop
            $status = 'Changed'
        }
    } catch {
        $PSCmdlet.WriteError($_)
        $status = 'Failed'
    }
    [pscustomobject]@{ Server = $Server; Command = $step.Set; Change = $summary; Status = $status }
}
