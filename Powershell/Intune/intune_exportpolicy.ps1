#Requires -Modules Microsoft.Graph.Authentication, @{ ModuleName = 'IntuneBackupAndRestore'; ModuleVersion = '4.0.0' }

<#
.SYNOPSIS
    Back up Intune settings and Conditional Access policies to files.

.DESCRIPTION
    Saves the Intune configuration as JSON files with the IntuneBackupAndRestore module, and
    each Conditional Access policy as its own JSON file. With -IncludeWord it also writes one
    Word document that describes both, with the M365Documentation module. Changes nothing in
    the tenant. Returns one object per part.

.PARAMETER Path
    The folder to save to. It must be new or empty, so an old backup is never mixed in.

.PARAMETER IncludeWord
    Also write IntuneAndConditionalAccess.docx. This opens a second sign-in window.

.INPUTS
    None.

.OUTPUTS
    System.Management.Automation.PSCustomObject

.EXAMPLE
    .\intune_exportpolicy.ps1 -Path C:\temp\IntuneBackup

    Saves the JSON files.

.EXAMPLE
    .\intune_exportpolicy.ps1 -Path "C:\temp\IntuneBackup-$(Get-Date -Format yyyy-MM-dd)"

    Saves to a folder named after today's date.

.EXAMPLE
    .\intune_exportpolicy.ps1 -Path C:\temp\IntuneBackup -IncludeWord

    Saves the JSON files and the Word document.

.NOTES
    Requires IntuneBackupAndRestore 4.0 or later. -IncludeWord needs PowerShell 7 and the
    M365Documentation, MSAL.PS and PSWriteOffice 1.0.2 modules. M365Documentation 3.7.0 can't
    write the document with PSWriteOffice 3.6 or 4.0. To install the right version beside them:
    Install-PSResource PSWriteOffice -Version 1.0.2
    Connect first:
    Connect-MgGraph -Scopes Policy.Read.All, DeviceManagementApps.ReadWrite.All, DeviceManagementConfiguration.ReadWrite.All, DeviceManagementServiceConfig.ReadWrite.All, DeviceManagementManagedDevices.ReadWrite.All, DeviceManagementScripts.ReadWrite.All
    IntuneBackupAndRestore insists on the ReadWrite permissions even for a backup, and signs
    you in again if one is missing.
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Path,

    [Parameter()]
    [switch]$IncludeWord
)

Set-StrictMode -Version 3.0

if (-not (Get-MgContext)) {
    throw 'Not connected to Microsoft Graph. The command to connect is in the notes: Get-Help .\intune_exportpolicy.ps1 -Full'
}
# Loaded first, so a missing module shows up before the backup starts.
if ($IncludeWord) {
    if (Get-Module -Name PSWriteOffice | Where-Object Version -NE '1.0.2') {
        throw 'Another version of PSWriteOffice is loaded. Open a new PowerShell window and try again.'
    }
    # Without this, M365Documentation picks the newest version, which it can't work with.
    Import-Module -Name PSWriteOffice -RequiredVersion 1.0.2 -ErrorAction Stop
    Import-Module -Name M365Documentation -ErrorAction Stop
}

$folder = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
if ((Test-Path -LiteralPath $folder) -and (Get-ChildItem -LiteralPath $folder -Force | Select-Object -First 1)) {
    throw "$folder already has files in it. Use a new folder."
}
$policyFolder = Join-Path -Path $folder -ChildPath 'Conditional Access'
$null = New-Item -ItemType Directory -Path $policyFolder -Force -ErrorAction Stop

# Conditional Access goes first: the Intune module may replace the sign-in with one that can't read it.
$count = 0
$uri = 'https://graph.microsoft.com/v1.0/identity/conditionalAccess/policies'
while ($uri) {
    # PSObject keeps the order of the fields, so two backups can be compared.
    $page = Invoke-MgGraphRequest -Method GET -Uri $uri -OutputType PSObject -ErrorAction Stop
    foreach ($policy in $page.value) {
        $name = $policy.displayName -replace '[\\/:*?"<>|\[\]\x00-\x1f]', '_'
        # The ID keeps two policies with the same name apart.
        $file = Join-Path -Path $policyFolder -ChildPath "$name ($($policy.id)).json"
        ConvertTo-Json -InputObject $policy -Depth 20 | Set-Content -LiteralPath $file -Encoding UTF8 -ErrorAction Stop
        $count++
    }
    $next = $page.PSObject.Properties['@odata.nextLink']
    $uri = if ($next) { $next.Value } else { $null }
}
[pscustomobject]@{ Part = 'Conditional Access'; Path = $policyFolder; Files = $count }

$intuneFolder = Join-Path -Path $folder -ChildPath 'Intune'
$null = New-Item -ItemType Directory -Path $intuneFolder -ErrorAction Stop
# No -ErrorAction Stop here: one part that fails shouldn't lose the rest.
$null = Start-IntuneBackup -Path $intuneFolder
[pscustomobject]@{
    Part  = 'Intune'
    Path  = $intuneFolder
    Files = @(Get-ChildItem -LiteralPath $intuneFolder -Recurse -File).Count
}

if ($IncludeWord) {
    $document = Join-Path -Path $folder -ChildPath 'IntuneAndConditionalAccess.docx'
    $null = Connect-M365Doc -ErrorAction Stop
    $sections = @((Get-M365DocValidSection -Components Intune).SectionName) + 'AADConditionalAccess'
    $content = Get-M365Doc -Components Intune, AzureAD -IncludeSections $sections
    try {
        $null = $content | Write-M365DocWord -FullDocumentationPath $document -ErrorAction Stop
    } catch {
        # The module copies its template first, so a failure leaves a document that looks finished.
        Remove-Item -LiteralPath $document -ErrorAction SilentlyContinue
        throw "The JSON files are saved, but the Word document failed: $($_.Exception.Message)"
    }
    if (-not (Test-Path -LiteralPath $document)) { throw "The Word document wasn't created: $document" }
    [pscustomobject]@{ Part = 'Word document'; Path = $document; Files = 1 }
}
