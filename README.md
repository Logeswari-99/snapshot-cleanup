# VM Snapshot Cleanup

A PowerCLI script that finds VM snapshots older than a configurable age
across an entire vCenter, reports on them, and only deletes them if
explicitly told to.

## Why I built this

Forgotten snapshots are one of the most common — and most preventable —
causes of datastore space exhaustion and VM performance degradation in
VMware environments. This script turns a recurring manual audit into a
one-line command.

## Requirements

- [VMware PowerCLI](https://developer.vmware.com/powercli) module
- vCenter account with permission to delete snapshots (only needed if using `-Remove`)

## Usage

**Report only (safe, default behavior):**
```powershell
.\Remove-OldSnapshots.ps1 -vCenterServer vcenter01.contoso.local -MaxAgeDays 7
```

**Actually delete old snapshots:**
```powershell
.\Remove-OldSnapshots.ps1 -vCenterServer vcenter01.contoso.local -MaxAgeDays 7 -Remove
```

## Parameters

| Parameter | Description | Default |
|---|---|---|
| `vCenterServer` | vCenter FQDN or IP (required) | — |
| `MaxAgeDays` | Snapshots older than this are flagged | 7 |
| `Remove` | Actually delete flagged snapshots | off (report-only) |
| `OutputPath` | Where to save the CSV report | current directory |

## Safety design

This script is **report-only by default**. It will never delete anything
unless you explicitly pass `-Remove`. It also supports `-WhatIf` since it's
built with `SupportsShouldProcess`, so you can preview exactly what would be
removed:

```powershell
.\Remove-OldSnapshots.ps1 -vCenterServer vcenter01.contoso.local -Remove -WhatIf
```

## Sample output

```
Found 3 snapshot(s) older than 7 day(s):

VM      Name              Created              AgeDays SizeGB Description
--      ----              -------              ------- ------ -----------
APP01   Pre-patch-backup  2026-06-20 14:03:00   12.5    8.2    Before patch Tuesday
DB01    test-snap         2026-06-18 09:15:00   14.8    22.1
WEB01   before-upgrade    2026-06-21 11:40:00   11.2    4.6    Before .NET upgrade
```
