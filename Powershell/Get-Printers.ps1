function Get-Printers ($IPv4) {
begin {
$prntr = New-Object -ComObject olePrn.OleSNMP
}
process {
$snmp.open($IPv4, 'public', 2, 3000)
try {
$name = $prntr.Get('.1.3.6.1.2.1.1.5.0')
$desc = $prntr.Get('.1.3.6.1.2.1.1.1.0')
$addr = ($prntr.Gettree('.1.3.6.1.2.1.4.20.1.1') | ? {$_ -match '(?:[^\.]{1,3}\.){3}[^\.]{1,3}$' -and $_ -notmatch '127\.0\.0\.1'} | % {$i = $_.split('.'); "$($i[-4]).$($i[-3]).$($i[-2]).$($i[-1])"}) -join ';'
} catch {
$name = $desc = $addr = $null
}
[pscustomobject]@{
IP = $IPv4
Name = $name
Description = $desc
Addresses = $addr
}
}
}
$Computers = get-content "C:\users\someuser\sometextfile.txt"
foreach ($computer in $computers){
$computer = $computer.replace(' ','')
% {if (test-connection "$computer" -count 1 -q) {Get-SNMPData "$computer"}}}