Get-ADUser -Filter * -prop proxyaddresses | ForEach-Object {
    $pr = $_.proxyaddresses -like "*@contoso.com"
    Set-ADUser $_ -Remove @{proxyaddresses=$pr}
    }