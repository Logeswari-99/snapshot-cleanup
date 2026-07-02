<#
.SYNOPSIS
    Finds VM snapshots older than a specified age and reports on (or removes) them.

.DESCRIPTION
    Old snapshots are one of the most common causes of datastore space issues
    and VM performance problems in VMware environments. This script scans all
    VMs for snapshots older than a given number of days, reports on them, and
    only deletes them if the -Remove switch is explicitly passed.

.PARAMETER vCenterServer
    FQDN or IP of the vCenter server to connect to.

.PARAMETER MaxAgeDays
    Snapshots older than this many days are flagged. Default: 7.

.PARAMETER Remove
    Switch. If set, actually deletes flagged snapshots. Without this switch,
    the script only reports what it WOULD delete (safe by default).

.PARAMETER OutputPath
    Folder to save the CSV report to. Default: current directory.

.EXAMPLE
    # Report only — safe to run anytime
    .\Remove-OldSnapshots.ps1 -vCenterServer vcenter01.contoso.local -MaxAgeDays 7

.EXAMPLE
    # Actually remove old snapshots (use with caution)
    .\Remove-OldSnapshots.ps1 -vCenterServer vcenter01.contoso.local -MaxAgeDays 7 -Remove

.NOTES
    Author: [Your Name]
    Requires: VMware PowerCLI module
    Defaults to REPORT-ONLY mode. Deletion requires explicit -Remove flag.
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$vCenterServer,

    [int]$MaxAgeDays = 7,

    [switch]$Remove,

    [string]$OutputPath = "."
)

if (-not (Get-Module -ListAvailable -Name VMware.PowerCLI)) {
    Write-Error "VMware PowerCLI module not found. Install it with: Install-Module VMware.PowerCLI -Scope CurrentUser"
    return
}

Import-Module VMware.PowerCLI -ErrorAction Stop
Set-PowerCLIConfiguration -InvalidCertificateAction Ignore -Confirm:$false | Out-Null

try {
    Write-Host "Connecting to vCenter: $vCenterServer ..." -ForegroundColor Cyan
    Connect-VIServer -Server $vCenterServer -ErrorAction Stop | Out-Null
}
catch {
    Write-Error "Failed to connect to vCenter: $_"
    return
}

Write-Host "Scanning all VMs for snapshots older than $MaxAgeDays day(s)..." -ForegroundColor Cyan

$cutoffDate = (Get-Date).AddDays(-$MaxAgeDays)

$oldSnapshots = Get-VM | Get-Snapshot | Where-Object { $_.Created -lt $cutoffDate }

if (-not $oldSnapshots) {
    Write-Host "No snapshots older than $MaxAgeDays day(s) found. Nothing to do." -ForegroundColor Green
    Disconnect-VIServer -Server $vCenterServer -Confirm:$false
    return
}

$report = $oldSnapshots | Select-Object `
    @{N = "VM"; E = { $_.VM.Name } },
    Name,
    Created,
    @{N = "AgeDays"; E = { [math]::Round(((Get-Date) - $_.Created).TotalDays, 1) } },
    @{N = "SizeGB"; E = { [math]::Round($_.SizeGB, 2) } },
    Description

Write-Host "`nFound $($report.Count) snapshot(s) older than $MaxAgeDays day(s):" -ForegroundColor Yellow
$report | Format-Table -AutoSize

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$csvPath = Join-Path $OutputPath "OldSnapshots_$timestamp.csv"
$report | Export-Csv -Path $csvPath -NoTypeInformation
Write-Host "Report saved to: $csvPath" -ForegroundColor Green

if ($Remove) {
    Write-Host "`n-Remove flag set. Deleting flagged snapshots..." -ForegroundColor Red
    foreach ($snap in $oldSnapshots) {
        if ($PSCmdlet.ShouldProcess("$($snap.VM.Name) - $($snap.Name)", "Remove Snapshot")) {
            try {
                Remove-Snapshot -Snapshot $snap -Confirm:$false -ErrorAction Stop
                Write-Host "Removed snapshot '$($snap.Name)' on VM '$($snap.VM.Name)'" -ForegroundColor Green
            }
            catch {
                Write-Warning "Failed to remove snapshot on $($snap.VM.Name): $_"
            }
        }
    }
}
else {
    Write-Host "`nReport-only mode: no snapshots were deleted. Re-run with -Remove to delete them." -ForegroundColor Yellow
}

Disconnect-VIServer -Server $vCenterServer -Confirm:$false
Write-Host "Done." -ForegroundColor Cyan
