#Requires -Modules DnsServer

<#
.SYNOPSIS
    Remove the DNS records a dead domain controller left behind.

.DESCRIPTION
    Looks in each zone for A, AAAA, NS, CNAME, SRV and PTR records that point to the dead domain
    controller, by name or by IP address, and removes them. You need DNS admin rights on the
    server. Returns one object per matching record, whether or not it was removed.

    This only cleans DNS. Remove the server's metadata from Active Directory first, or the
    records come back. SOA records are left alone.

.PARAMETER ComputerName
    Full DNS name of the dead domain controller.

.PARAMETER ZoneName
    Zones to clean. Include the _msdcs zone, which holds the domain controller SRV records.

.PARAMETER IPAddress
    The dead server's old address. Leave it out if another machine uses that address now,
    because A records that point to it are removed too.

.PARAMETER DnsServer
    DNS server to work on. Defaults to this computer.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\cleanup_dead_dc.ps1 -ComputerName dc01.contoso.com -ZoneName contoso.com, _msdcs.contoso.com -WhatIf

    Lists the records that would be removed.

.EXAMPLE
    .\cleanup_dead_dc.ps1 -ComputerName dc01.contoso.com -ZoneName contoso.com -IPAddress 192.0.2.10

    Also matches A records by address, and asks before each removal.

.EXAMPLE
    .\cleanup_dead_dc.ps1 -ComputerName dc01.contoso.com -ZoneName contoso.com -DnsServer dc02 -Confirm:$false

    Works on another DNS server without asking.

.NOTES
    Requires the DnsServer module (RSAT) and DNS admin rights.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[^.\s]+\.\S+$')]
    [string]$ComputerName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ZoneName,

    [Parameter()]
    [ipaddress]$IPAddress,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$DnsServer = $env:COMPUTERNAME
)

Set-StrictMode -Version 3.0

$deadName = $ComputerName.TrimEnd('.')

foreach ($zone in $ZoneName) {
    try {
        $records = @(Get-DnsServerResourceRecord -ZoneName $zone -ComputerName $DnsServer -ErrorAction Stop)
    } catch {
        Write-Error -Message "Can't read zone '$zone' on '$DnsServer': $($_.Exception.Message)" -TargetObject $zone
        continue
    }

    foreach ($record in $records) {
        $target = switch ($record.RecordType) {
            'A' { $record.RecordData.IPv4Address }
            'AAAA' { $record.RecordData.IPv6Address }
            'NS' { $record.RecordData.NameServer }
            'CNAME' { $record.RecordData.HostNameAlias }
            'SRV' { $record.RecordData.DomainName }
            'PTR' { $record.RecordData.PtrDomainName }
            default { $null }
        }
        if ($null -eq $target) { continue }

        # DNS returns names with a trailing dot, so an unadjusted comparison never matches.
        $target = "$target".TrimEnd('.')
        $ownName = "$($record.HostName).$zone"
        $isMatch = if ($record.RecordType -in 'A', 'AAAA') {
            ($IPAddress -and $target -eq "$IPAddress") -or $ownName -eq $deadName
        } else {
            $target -eq $deadName
        }
        if (-not $isMatch) { continue }

        $action = 'Skipped'
        $label = "$($record.HostName) $($record.RecordType) $target in $zone"
        if ($PSCmdlet.ShouldProcess($label, 'Remove DNS record')) {
            $removeParams = @{
                ZoneName     = $zone
                InputObject  = $record
                ComputerName = $DnsServer
                Force        = $true
                Confirm      = $false
                ErrorAction  = 'Stop'
            }
            try {
                Remove-DnsServerResourceRecord @removeParams
                $action = 'Removed'
            } catch {
                $PSCmdlet.WriteError($_)
                $action = 'Failed'
            }
        }

        [pscustomobject]@{
            ZoneName   = $zone
            HostName   = $record.HostName
            RecordType = $record.RecordType
            Target     = $target
            Action     = $action
        }
    }
}
