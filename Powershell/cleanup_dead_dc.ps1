$dnszone = "contoso.com"
$ip = "192.0.2.10"
$fqdn = "dc01.contoso.com"
$dnsrecords = Get-DnsServerResourceRecord -ZoneName $dnszone
$deadDC = $dnsrecords | Where-Object {$_.RecordData.IPv4Address -eq $ip -or $_.RecordData.NameServer -eq $ip -or $_.RecordData.DomainName -eq $fqdn}
Remove-DnsServerResourceRecord-ZoneName $deadDC

Get-DnsServerResourceRecord -ZoneName "_msdcs.contoso.internal” 
Where-Object {$_.RecordData.IPv4Address -eq $ip -or $_.RecordData.NameServer -eq $fqdn -or $_.RecordData.DomainName -eq $fqdn}
Remove-DnsServerResourceRecord-ZoneName $deadDC