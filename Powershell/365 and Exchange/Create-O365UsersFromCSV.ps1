#Requires -Version 7.0
#Requires -Modules Microsoft.Graph.Users

<#
.SYNOPSIS
    Create Microsoft 365 users from a CSV file, each with a random password.

.DESCRIPTION
    Creates one user per row. Every user gets a different random password and has to change it
    at first sign-in. The passwords go to an encrypted file that only you can open, on this
    computer. They are never shown on screen. Returns one object per row.

    To read the passwords later:
    Import-Clixml .\new-users.clixml | ForEach-Object { $_.GetNetworkCredential() } | Select-Object UserName, Password

.PARAMETER Path
    The CSV file, with the columns FirstName, LastName and EmailAddress.

.PARAMETER OutputPath
    Where to save the passwords. The file must not exist yet.

.PARAMETER UsageLocation
    Two-letter country code. Microsoft needs it before you can assign licenses.

.PARAMETER PasswordLength
    Length of each password.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\Create-O365UsersFromCSV.ps1 -Path .\users.csv -OutputPath .\new-users.clixml -WhatIf

    Checks the file and shows who would be created.

.EXAMPLE
    .\Create-O365UsersFromCSV.ps1 -Path .\users.csv -OutputPath .\new-users.clixml

    Creates the users.

.EXAMPLE
    .\Create-O365UsersFromCSV.ps1 -Path .\users.csv -OutputPath .\new-users.clixml -UsageLocation GB -PasswordLength 24

    Creates users in the United Kingdom with longer passwords.

.NOTES
    Windows only, because the password file is encrypted with your Windows account.
    Requires Microsoft.Graph.Users. Connect first:
    Connect-MgGraph -Scopes User.ReadWrite.All
#>
[CmdletBinding(SupportsShouldProcess)]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [Alias('CSVPath')]
    [ValidateScript({
            if (-not (Test-Path -LiteralPath $_ -PathType Leaf)) { throw "File not found: $_" }
            $true
        })]
    [string]$Path,

    [Parameter(Mandatory)]
    [ValidateScript({
            if (Test-Path -LiteralPath $_) { throw "File already exists: $_" }
            $true
        })]
    [string]$OutputPath,

    [Parameter()]
    [ValidatePattern('^[A-Z]{2}$')]
    [string]$UsageLocation = 'US',

    [Parameter()]
    [ValidateRange(12, 128)]
    [int]$PasswordLength = 16
)

Set-StrictMode -Version 3.0

function New-RandomPassword {
    <#
    .SYNOPSIS
        Return a random password with at least one lowercase, uppercase, digit and symbol.
    #>
    [CmdletBinding()]
    [OutputType([securestring])]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Changes nothing.')]
    param(
        [Parameter(Mandatory)]
        [ValidateRange(12, 128)]
        [int]$Length
    )

    # No 0/O or 1/l/I, because people read these out over the phone.
    $sets = 'abcdefghijkmnopqrstuvwxyz', 'ABCDEFGHJKLMNPQRSTUVWXYZ', '23456789', '!$%&^.#;'
    $all = $sets -join ''
    $characters = [char[]]::new($Length)
    for ($i = 0; $i -lt $Length; $i++) {
        $source = if ($i -lt $sets.Count) { $sets[$i] } else { $all }
        $characters[$i] = $source[[System.Security.Cryptography.RandomNumberGenerator]::GetInt32($source.Length)]
    }
    for ($i = $Length - 1; $i -gt 0; $i--) {
        $j = [System.Security.Cryptography.RandomNumberGenerator]::GetInt32($i + 1)
        $characters[$i], $characters[$j] = $characters[$j], $characters[$i]
    }

    $password = [securestring]::new()
    foreach ($character in $characters) { $password.AppendChar($character) }
    [array]::Clear($characters, 0, $Length)
    $password.MakeReadOnly()
    $password
}

if (-not $IsWindows) { throw 'Run this on Windows. Elsewhere the password file would not be encrypted.' }
if (-not (Get-MgContext)) {
    throw 'Not connected to Microsoft Graph. Run: Connect-MgGraph -Scopes User.ReadWrite.All'
}

$rows = @(Import-Csv -LiteralPath $Path)
$columns = @(if ($rows) { $rows[0].PSObject.Properties.Name })
$missing = @('FirstName', 'LastName', 'EmailAddress' | Where-Object { $_ -notin $columns })
if ($missing) {
    throw "'$Path' has no rows or lacks these columns: $($missing -join ', ')"
}

$created = [System.Collections.Generic.List[pscredential]]::new()
if (-not $WhatIfPreference) {
    # Created first, so a bad path stops the script before any password changes.
    $null = New-Item -Path $OutputPath -ItemType File -Confirm:$false -ErrorAction Stop
}
try {
    foreach ($row in $rows) {
        $address = "$($row.EmailAddress)".Trim()
        $status = 'Skipped'

        if (-not ($row.FirstName -and $row.LastName) -or $address -notmatch '^[^@\s]+@[^@\s]+$') {
            Write-Error -Message "Row needs FirstName, LastName and a valid EmailAddress: '$address'" -TargetObject $row
            $status = 'Invalid'
        } elseif ($PSCmdlet.ShouldProcess($address, 'Create user')) {
            $credential = [pscredential]::new($address, (New-RandomPassword -Length $PasswordLength))
            $body = @{
                AccountEnabled    = $true
                DisplayName       = "$($row.FirstName) $($row.LastName)"
                GivenName         = $row.FirstName
                Surname           = $row.LastName
                UserPrincipalName = $address
                MailNickname      = ($address -split '@')[0]
                UsageLocation     = $UsageLocation
                PasswordProfile   = @{
                    Password                      = $credential.GetNetworkCredential().Password
                    ForceChangePasswordNextSignIn = $true
                }
            }
            try {
                $null = New-MgUser -BodyParameter $body -Confirm:$false -ErrorAction Stop
                $created.Add($credential)
                $status = 'Created'
            } catch {
                $PSCmdlet.WriteError($_)
                $status = 'Failed'
            }
        }
        [pscustomobject]@{ EmailAddress = $address; Status = $status }
    }
} finally {
    # Runs after Ctrl+C or a crash too, so a password that was set is never lost.
    if ($created.Count) {
        $created | Export-Clixml -LiteralPath $OutputPath -Confirm:$false
    } elseif (-not $WhatIfPreference) {
        Remove-Item -LiteralPath $OutputPath -Confirm:$false
    }
}
