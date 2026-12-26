# Define parameters for your environment
$BrevoAPIEndpoint = "https://api.brevo.com/v3/smtp/email"
$BrevoAPIKey = "YOUR_BREVO_API_KEY"
$EmailSender = "sender@contoso.com"
$EmailRecipient = "recipient@contoso.com"
$EmailSubject = "Azure App Registration Client and Certificate Expiration Report"

# Get all app registrations in Azure AD
$appRegistrations = az ad app list --output json | ConvertFrom-Json

if (-not $appRegistrations) {
    Write-Output "No app registrations found."
    return
}

# Create a report to store the results
$report = @()

# Define the threshold dates (3 months and 30 days from now)
$thresholdDate3Months = (Get-Date).AddMonths(3)
$thresholdDate30Days = (Get-Date).AddDays(30)

# Loop through each app registration to find client secrets and certificates
foreach ($app in $appRegistrations) {
    $appId = $app.appId
    $displayName = $app.displayName

    # Get all credentials for the app registration
    $credentials = az ad app credential list --id $appId --output json | ConvertFrom-Json

    if (-not $credentials) {
        Write-Output "No credentials found for app: $displayName"
        continue
    }

    # Check client secrets and certificates based on their structure
    foreach ($credential in $credentials) {
        $endDateTime = [datetime]::Parse($credential.endDateTime)
        
        if ($endDateTime -lt $thresholdDate3Months) {
            # Determine if it's a client secret or certificate
            $type = if ($credential.customKeyIdentifier) { "Certificate" } else { "Client Secret" }
            
            # Add to the report
            $report += @{
                'App Name' = $displayName
                'Type' = $type
                'EndDate' = $endDateTime
                'IsUrgent' = $endDateTime -lt $thresholdDate30Days
            }
        }
    }
}

# If the report is empty, handle it gracefully
if (-not $report) {
    $htmlBody = "<h2>No expiring credentials within the next 3 months.</h2>"
} else {
    # Create the HTML table for the email body
    $htmlBody = "<h2>Azure App Registration Client and Certificate Expiration Report</h2>"
    $htmlBody += "<table border='1' cellpadding='5' cellspacing='0'>"
    $htmlBody += "<tr><th>App Name</th><th>Type</th><th>End Date</th></tr>"

    foreach ($item in $report) {
        $appName = $item.'App Name'
        $type = $item.'Type'
        $endDate = $item.'EndDate'
        $isUrgent = $item.'IsUrgent'

        # Apply styling to rows with expiration dates 30 days or less
        $rowStyle = if ($isUrgent) { "background-color: #ffcccc;" } else { "" }

        $htmlBody += "<tr style='$rowStyle'><td>$appName</td><td>$type</td><td>$endDate</td></tr>"
    }

    $htmlBody += "</table>"
}

# Create the email payload for Brevo with HTML content
$emailPayload = @{
    "sender" = @{
        "name" = "Report Bot"
        "email" = $EmailSender
    }
    "to" = @(
        @{
            "email" = $EmailRecipient
            "name" = "Recipient Name"
        }
    )
    "subject" = $EmailSubject
    "htmlContent" = $htmlBody
}

# Send the email using Brevo's API
$headers = @{
    "api-key" = $BrevoAPIKey
}

Invoke-RestMethod -Method POST -Uri $BrevoAPIEndpoint -Headers $headers -Body (ConvertTo-Json $emailPayload) -ContentType "application/json"