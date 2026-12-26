$Password = "YOUR_SERVER_PASSWORD"
$LocationID = 1
iex (new-object Net.WebClient).DownloadString('https://bit.ly/LTPoSh'); Install-LTService -Server "https://example.hostedrmm.com" -Password $Password -LocationID $LocationID -Force