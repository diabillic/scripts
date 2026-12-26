<#
.SYNOPSIS
    Read name, description and addresses from network printers over SNMP.

.DESCRIPTION
    Pings each address, then asks for its SNMP system name, description and IP addresses.
    Returns one object per address, including the ones that didn't answer. Changes nothing.

.PARAMETER ComputerName
    Printer addresses or names. Accepts pipeline input, so you can pipe in a text file.

.PARAMETER Community
    SNMP read community. Most printers ship with 'public'.

.PARAMETER TimeoutMilliseconds
    How long to wait for each SNMP answer. Raise it for printers behind a slow link.

.INPUTS
    System.String

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\Get-Printers.ps1 -ComputerName 192.0.2.20

    Checks one printer.

.EXAMPLE
    Get-Content -Path .\printers.txt | .\Get-Printers.ps1 | Export-Csv -Path .\printers.csv -NoTypeInformation

    Checks every address in a file and saves the result.

.EXAMPLE
    Get-Content -Path .\printers.txt | .\Get-Printers.ps1 | Where-Object Status -ne 'OK'

    Lists the printers that didn't answer.

.NOTES
    Windows only: uses the olePrn.OleSNMP COM object that comes with Windows.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory, ValueFromPipeline)]
    [AllowEmptyString()]
    [string[]]$ComputerName,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$Community = 'public',

    [Parameter()]
    [ValidateRange(100, 60000)]
    [int]$TimeoutMilliseconds = 3000
)

begin {
    Set-StrictMode -Version 3.0
    $retryCount = 2
    $snmp = New-Object -ComObject 'olePrn.OleSNMP'
}

process {
    foreach ($entry in $ComputerName) {
        $address = $entry.Trim()
        if (-not $address) { continue }

        $result = [ordered]@{
            ComputerName = $address
            Name         = $null
            Description  = $null
            Addresses    = $null
            Status       = 'OK'
        }

        if (-not (Test-Connection -ComputerName $address -Count 1 -Quiet)) {
            $result.Status = 'NoPing'
            [pscustomobject]$result
            continue
        }

        try {
            $snmp.Open($address, $Community, $retryCount, $TimeoutMilliseconds)
            $result.Name = $snmp.Get('.1.3.6.1.2.1.1.5.0')
            $result.Description = $snmp.Get('.1.3.6.1.2.1.1.1.0')
            # The address is the last four parts of each object ID in the ipAdEntAddr table.
            $found = foreach ($item in $snmp.GetTree('.1.3.6.1.2.1.4.20.1.1')) {
                if ("$item" -match '(?:^|\.)((?:\d{1,3}\.){3}\d{1,3})$' -and $Matches[1] -ne '127.0.0.1') {
                    $Matches[1]
                }
            }
            $result.Addresses = ($found | Select-Object -Unique) -join ';'
        } catch {
            Write-Verbose -Message "SNMP failed for ${address}: $($_.Exception.Message)"
            $result.Status = 'NoSnmp'
        } finally {
            $snmp.Close()
        }
        [pscustomobject]$result
    }
}

end {
    [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($snmp)
}
