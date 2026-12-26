# Define the registry path
$systemregistryPath = "HKLM\Software\Microsoft\Windows\CurrentVersion\CapbilityAccessManager\ConsentStore\"


# Check if the registry path exists, and create it if it doesn't
if (-not (Test-Path $systemregistryPath)) {
    New-Item -Path $systemregistryPath -Force | Out-Null
}

# Set the registry value to prevent web capture
Set-ItemProperty -Path $systemregistryPath -Name "graphicsCaptureProgrammatic" -Value Deny

# Display a confirmation message
Write-Host "Desktop app screenshot capture feature has been disabled."