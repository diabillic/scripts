$userregistryPath = "HKCU\Software\Microsoft\Windows\CurrentVersion\CapbilityAccessManager\ConsentStore\"

if (-not (Test-Path $userregistryPath)) {
    New-Item -Path $userregistryPath -Force | Out-Null
}

Set-ItemProperty -Path $userregistryPath -Name "graphicsCaptureProgrammatic" -Value Deny

# Display a confirmation message
Write-Host "Desktop app screenshot capture feature has been disabled."