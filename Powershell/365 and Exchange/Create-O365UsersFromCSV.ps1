# ============================================================================
# Office 365 Batch User Creation Script
# ============================================================================
# This script creates Office 365 users from a CSV file and generates random
# passwords for each user. Results are exported to a CSV file.
#
# CSV Format Required:
# FirstName,LastName,EmailAddress
# John,Doe,john.doe@contoso.com
# Jane,Smith,jane.smith@contoso.com
# ============================================================================

param(
    [Parameter(Mandatory=$false)]
    [string]$CSVPath = ".\users.csv",
    
    [Parameter(Mandatory=$false)]
    [string]$OutputPath = ".\user_credentials.csv",
    
    [Parameter(Mandatory=$false)]
    [string]$UsageLocation = "US"
)

# ============================================================================
# Fixed Password Configuration
# ============================================================================
$FixedPassword = "CHANGE_ME"

# ============================================================================
# Main Script
# ============================================================================

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Office 365 Batch User Creation" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Check if CSV file exists
if (-not (Test-Path $CSVPath)) {
    Write-Host "ERROR: CSV file not found at: $CSVPath" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please create a CSV file with the following format:" -ForegroundColor Yellow
    Write-Host "FirstName,LastName,EmailAddress" -ForegroundColor Yellow
    Write-Host "John,Doe,john.doe@contoso.com" -ForegroundColor Yellow
    Write-Host "Jane,Smith,jane.smith@contoso.com" -ForegroundColor Yellow
    exit 1
}

# Check if Microsoft Graph PowerShell module is installed
Write-Host "Checking for Microsoft Graph PowerShell module..." -ForegroundColor Yellow
if (-not (Get-Module -ListAvailable -Name Microsoft.Graph.Users)) {
    Write-Host "Microsoft Graph PowerShell module not found." -ForegroundColor Red
    Write-Host "Installing Microsoft Graph PowerShell module..." -ForegroundColor Yellow
    Write-Host ""
    
    try {
        Install-Module -Name Microsoft.Graph -Scope CurrentUser -Force -AllowClobber
        Write-Host "Module installed successfully." -ForegroundColor Green
    } catch {
        Write-Host "ERROR: Failed to install Microsoft Graph module." -ForegroundColor Red
        Write-Host "Please run: Install-Module -Name Microsoft.Graph -Scope CurrentUser" -ForegroundColor Yellow
        exit 1
    }
}

# Import the module
Write-Host "Importing Microsoft Graph module..." -ForegroundColor Yellow
Import-Module Microsoft.Graph.Users

# Connect to Microsoft Graph
Write-Host ""
Write-Host "Connecting to Microsoft Graph..." -ForegroundColor Yellow
Write-Host "Please sign in with your Office 365 admin credentials." -ForegroundColor Cyan
Write-Host ""

try {
    Connect-MgGraph -Scopes "User.ReadWrite.All" -NoWelcome
    Write-Host "Successfully connected to Microsoft Graph." -ForegroundColor Green
} catch {
    Write-Host "ERROR: Failed to connect to Microsoft Graph." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# Read CSV file
Write-Host ""
Write-Host "Reading CSV file: $CSVPath" -ForegroundColor Yellow
$users = Import-Csv -Path $CSVPath

if ($users.Count -eq 0) {
    Write-Host "ERROR: No users found in CSV file." -ForegroundColor Red
    Disconnect-MgGraph
    exit 1
}

Write-Host "Found $($users.Count) user(s) to create." -ForegroundColor Green
Write-Host ""

# Array to store results
$results = @()

# Process each user
$successCount = 0
$failCount = 0

foreach ($user in $users) {
    Write-Host "--------------------------------------------" -ForegroundColor Gray
    Write-Host "Processing: $($user.FirstName) $($user.LastName)" -ForegroundColor Cyan
    
    # Validate required fields
    if ([string]::IsNullOrWhiteSpace($user.FirstName) -or 
        [string]::IsNullOrWhiteSpace($user.LastName) -or 
        [string]::IsNullOrWhiteSpace($user.EmailAddress)) {
        Write-Host "ERROR: Missing required fields (FirstName, LastName, or EmailAddress)" -ForegroundColor Red
        $failCount++
        
        $results += [PSCustomObject]@{
            FirstName = $user.FirstName
            LastName = $user.LastName
            EmailAddress = $user.EmailAddress
            UPN = $user.EmailAddress
            Password = "N/A"
            Status = "Failed - Missing Fields"
        }
        continue
    }
    
    # Use fixed password
    $password = $FixedPassword
    
    # Create password profile
    $passwordProfile = @{
        Password = $password
        ForceChangePasswordNextSignIn = $true
    }
    
    # Prepare user object
    $newUser = @{
        AccountEnabled = $true
        DisplayName = "$($user.FirstName) $($user.LastName)"
        GivenName = $user.FirstName
        Surname = $user.LastName
        UserPrincipalName = $user.EmailAddress
        MailNickname = $user.EmailAddress.Split('@')[0]
        UsageLocation = $UsageLocation
        PasswordProfile = $passwordProfile
    }
    
    # Attempt to create user
    try {
        Write-Host "Creating user: $($user.EmailAddress)" -ForegroundColor Yellow
        
        New-MgUser -BodyParameter $newUser -ErrorAction Stop | Out-Null
        
        Write-Host "SUCCESS: User created successfully" -ForegroundColor Green
        Write-Host "UPN: $($user.EmailAddress)" -ForegroundColor White
        Write-Host "Password: $password" -ForegroundColor White
        
        $successCount++
        
        $results += [PSCustomObject]@{
            FirstName = $user.FirstName
            LastName = $user.LastName
            EmailAddress = $user.EmailAddress
            UPN = $user.EmailAddress
            Password = $password
            Status = "Success"
        }
        
    } catch {
        Write-Host "ERROR: Failed to create user" -ForegroundColor Red
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        
        $failCount++
        
        $results += [PSCustomObject]@{
            FirstName = $user.FirstName
            LastName = $user.LastName
            EmailAddress = $user.EmailAddress
            UPN = $user.EmailAddress
            Password = "N/A"
            Status = "Failed - $($_.Exception.Message)"
        }
    }
    
    Write-Host ""
}

# Export results to CSV
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Exporting results to: $OutputPath" -ForegroundColor Yellow
$results | Export-Csv -Path $OutputPath -NoTypeInformation -Encoding UTF8

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Summary" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Total Users Processed: $($users.Count)" -ForegroundColor White
Write-Host "Successfully Created: $successCount" -ForegroundColor Green
Write-Host "Failed: $failCount" -ForegroundColor Red
Write-Host ""
Write-Host "Credentials saved to: $OutputPath" -ForegroundColor Yellow
Write-Host ""
Write-Host "IMPORTANT: Store the credentials file securely!" -ForegroundColor Red
Write-Host "============================================" -ForegroundColor Cyan

# Disconnect from Microsoft Graph
Disconnect-MgGraph

Write-Host ""
Write-Host "Script completed." -ForegroundColor Green