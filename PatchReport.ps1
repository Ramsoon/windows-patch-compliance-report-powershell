<#
.SYNOPSIS
Generates a Windows Patch Compliance Report for one or more servers.

.DESCRIPTION
This script connects to each server listed in Servers.txt, retrieves Windows update status,
installed patches, pending reboot status, and Windows Update service state. It outputs the
data to CSV and HTML report formats and logs any failures for review.

.PARAMETER ServerList
Path to a text file containing server names (one per line).

.PARAMETER OutputPath
Folder where reports and logs will be saved.

.EXAMPLE
.\PatchReport.ps1 -ServerList ".\Servers.txt" -OutputPath ".\"
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$ServerList,

    [Parameter(Mandatory = $true)]
    [string]$OutputPath
)

# Ensure output directory exists
if (!(Test-Path $OutputPath)) {
    New-Item -ItemType Directory -Path $OutputPath | Out-Null
}

$LogFile = Join-Path $OutputPath "Log.txt"
$CsvReport = Join-Path $OutputPath "PatchReport.csv"
$HtmlReport = Join-Path $OutputPath "PatchReport.html"

# Start fresh logs
"" | Out-File $LogFile
"" | Out-File $CsvReport

# Read server names
$Servers = Get-Content $ServerList

# Results array
$Report = @()

foreach ($Server in $Servers) {

    Write-Host "Checking $Server ..." -ForegroundColor Cyan

    try {
        # Gather update and system info via remote query
        $Updates = Invoke-Command -ComputerName $Server -ScriptBlock {
            $lastUpdateDate = (Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 1).InstalledOn
            $pendingReboot = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending"
            $wuService = (Get-Service wuauserv).Status
            return [PSCustomObject]@{
                Server           = $env:COMPUTERNAME
                LastUpdate       = $lastUpdateDate
                PendingReboot    = $pendingReboot
                UpdateService    = $wuService
            }
        } -ErrorAction Stop

        $Report += $Updates
    }
    catch {
        Write-Output "[$(Get-Date)] Unable to query ${Server}: $_" | Out-File -Append $LogFile
    }
}

# Export CSV
$Report | Export-Csv -Path $CsvReport -NoTypeInformation

# Generate HTML Report
$Report | ConvertTo-Html `
    -Title "Patch Compliance Report" `
    -PreContent "<h1>Windows Patch Compliance Dashboard</h1>" `
    | Out-File $HtmlReport

Write-Host "`nReport Generated Successfully!" -ForegroundColor Green
Write-Host "CSV:  $CsvReport"
Write-Host "HTML: $HtmlReport"
Write-Host "Log:  $LogFile"
