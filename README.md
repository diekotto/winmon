# winmon

A lightweight, zero-dependency process monitor for Windows. Native WPF dashboard driven entirely by PowerShell — no installs, no runtimes, no browsers.

![Windows](https://img.shields.io/badge/platform-Windows-0078D6) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE) ![License](https://img.shields.io/badge/license-MIT-green)

## What it does

Monitors one or more Windows processes in real time and displays CPU and RAM usage in a native desktop window. Status indicators shift from green to amber to red based on configurable thresholds.

Designed for shared servers where you need visibility into service health without installing anything.

## Features

- **Native WPF window** — no browser, no WebView, ~15-20 MB RAM footprint.
- **Zero dependencies** — runs on any Windows machine with PowerShell 5.1+ (built into Windows 10 / Server 2016 and later).
- **Plain-text config** — edit a `.txt` file to add or remove monitored processes.
- **Per-process thresholds** — independent amber/red levels for CPU and RAM.
- **Live CPU calculation** — uses time-delta sampling for accurate readings.
- **Alert log** — timestamped entries when thresholds are crossed.

## Quick start

1. Download or clone the repo.
2. Edit `monitor-config.txt` to set the process names you want to monitor.
3. Run the monitor:

```powershell
powershell -ExecutionPolicy Bypass -File .\service-monitor.ps1
```

That's it.

## Configuration

All configuration lives in `monitor-config.txt`, placed in the same folder as the script.

### Global settings

```
refresh_seconds=3
window_title=Service Monitor
```

### Process blocks

Add one `[process]` block per service:

```
[process]
name=myapi
label=API Service
cpu_amber=25
cpu_red=50
ram_amber_mb=400
ram_red_mb=800
```

| Key            | Description                           |
| -------------- | ------------------------------------- |
| `name`         | Windows process name (without `.exe`) |
| `label`        | Friendly name displayed in the UI     |
| `cpu_amber`    | CPU % threshold for amber warning     |
| `cpu_red`      | CPU % threshold for red alert         |
| `ram_amber_mb` | RAM (MB) threshold for amber warning  |
| `ram_red_mb`   | RAM (MB) threshold for red alert      |

You can add as many `[process]` blocks as needed. Restart the monitor after editing the config.

## Running on startup

To launch automatically when the server boots, create a scheduled task:

```powershell
$action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File C:\path\to\service-monitor.ps1"

$trigger = New-ScheduledTaskTrigger -AtLogOn

Register-ScheduledTask `
    -TaskName "winmon" `
    -Action $action `
    -Trigger $trigger `
    -Description "Process monitor dashboard"
```

## Requirements

- Windows 10 / Server 2016 or later
- PowerShell 5.1+ (pre-installed)

No additional software, runtimes, or packages are required.

## License

[MIT](LICENSE)
