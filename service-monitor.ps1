# ============================================
# Process Monitor - WPF Dashboard
# ============================================
# Zero-dependency process monitor.
# Reads config from monitor-config.txt in the
# same folder as this script.
# ============================================

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# --- Resolve config path relative to script location ---
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$configPath = Join-Path $scriptDir "monitor-config.txt"

if (-not (Test-Path $configPath)) {
    [System.Windows.MessageBox]::Show(
        "Config file not found:`n$configPath",
        "Monitor Error",
        "OK", "Error"
    )
    exit 1
}

# --- Parse config ---
$configLines = Get-Content $configPath | Where-Object {
    $_ -and -not $_.StartsWith("#")
}

$global:refreshSeconds = 3
$global:windowTitle = "Service Monitor"
$global:processes = @()

$currentProcess = $null
foreach ($line in $configLines) {
    $line = $line.Trim()
    if ($line -eq "[process]") {
        if ($currentProcess) { $global:processes += $currentProcess }
        $currentProcess = @{
            name       = ""
            label      = ""
            cpu_amber  = 30
            cpu_red    = 60
            ram_amber  = 500
            ram_red    = 1000
        }
        continue
    }
    if ($line -match "^(\w+)\s*=\s*(.+)$") {
        $key = $Matches[1].Trim()
        $val = $Matches[2].Trim()
        if (-not $currentProcess) {
            switch ($key) {
                "refresh_seconds" { $global:refreshSeconds = [int]$val }
                "window_title"    { $global:windowTitle = $val }
            }
        } else {
            switch ($key) {
                "name"         { $currentProcess.name = $val }
                "label"        { $currentProcess.label = $val }
                "cpu_amber"    { $currentProcess.cpu_amber = [int]$val }
                "cpu_red"      { $currentProcess.cpu_red = [int]$val }
                "ram_amber_mb" { $currentProcess.ram_amber = [int]$val }
                "ram_red_mb"   { $currentProcess.ram_red = [int]$val }
            }
        }
    }
}
if ($currentProcess) { $global:processes += $currentProcess }

if ($global:processes.Count -eq 0) {
    [System.Windows.MessageBox]::Show(
        "No [process] blocks found in config.",
        "Monitor Error",
        "OK", "Error"
    )
    exit 1
}

$cpuCount = [Environment]::ProcessorCount

# --- Build XAML dynamically ---
$cardXaml = ""
$index = 0
foreach ($proc in $global:processes) {
    $cardXaml += @"
        <!-- Card: $($proc.label) -->
        <Border Background="#1e1e2e" CornerRadius="8" Padding="16" Margin="0,0,0,12">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <!-- Header row -->
                <TextBlock Grid.Row="0" Grid.Column="0"
                           Text="$($proc.label)"
                           Foreground="#cdd6f4" FontSize="16" FontWeight="SemiBold"/>
                <Ellipse Grid.Row="0" Grid.Column="1"
                         Name="status_$index" Width="14" Height="14"
                         Fill="#a6e3a1" VerticalAlignment="Center"/>

                <!-- Process name -->
                <TextBlock Grid.Row="1" Grid.Column="0" Grid.ColumnSpan="2"
                           Name="procInfo_$index"
                           Text="Process: $($proc.name)" Margin="0,4,0,8"
                           Foreground="#7f849c" FontSize="11"/>

                <!-- CPU -->
                <TextBlock Grid.Row="2" Grid.Column="0"
                           Name="cpuLabel_$index"
                           Text="CPU: --" Foreground="#bac2de" FontSize="13"/>
                <TextBlock Grid.Row="2" Grid.Column="1"
                           Name="cpuVal_$index"
                           Text="" Foreground="#7f849c" FontSize="11"
                           VerticalAlignment="Center"/>
                <Border Grid.Row="3" Grid.Column="0" Grid.ColumnSpan="2"
                        Background="#313244" CornerRadius="3"
                        Height="8" Margin="0,4,0,8">
                    <Border Name="cpuBar_$index"
                            Background="#a6e3a1" CornerRadius="3"
                            HorizontalAlignment="Left" Width="0"/>
                </Border>

                <!-- RAM -->
                <TextBlock Grid.Row="4" Grid.Column="0"
                           Name="ramLabel_$index"
                           Text="RAM: --" Foreground="#bac2de" FontSize="13"/>
                <TextBlock Grid.Row="4" Grid.Column="1"
                           Name="ramVal_$index"
                           Text="" Foreground="#7f849c" FontSize="11"
                           VerticalAlignment="Center"/>
            </Grid>
        </Border>
"@
    $index++
}

# Compute window height based on process count
$windowHeight = 200 + ($global:processes.Count * 170)
if ($windowHeight -gt 700) { $windowHeight = 700 }

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$($global:windowTitle)"
        Width="420" Height="$windowHeight"
        MinWidth="360" MinHeight="300"
        Background="#11111b"
        WindowStartupLocation="CenterScreen"
        ResizeMode="CanResizeWithGrip">
    <Grid Margin="16">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Title bar -->
        <StackPanel Grid.Row="0" Margin="0,0,0,12">
            <TextBlock Text="$($global:windowTitle)"
                       Foreground="#cdd6f4" FontSize="20" FontWeight="Bold"/>
            <TextBlock Name="lastUpdate"
                       Text="Starting..."
                       Foreground="#585b70" FontSize="11" Margin="0,2,0,0"/>
        </StackPanel>

        <!-- Scrollable cards area -->
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
            <StackPanel Name="cardsPanel">
                $cardXaml
            </StackPanel>
        </ScrollViewer>

        <!-- Log area -->
        <Border Grid.Row="2" Background="#1e1e2e" CornerRadius="6"
                Padding="8" Margin="0,10,0,0" MaxHeight="100">
            <ScrollViewer Name="logScroll" VerticalScrollBarVisibility="Auto">
                <TextBlock Name="logArea"
                           Foreground="#7f849c" FontSize="10.5"
                           TextWrapping="Wrap" Text="Monitor starting..."/>
            </ScrollViewer>
        </Border>
    </Grid>
</Window>
"@

# --- Load window ---
$reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($xaml))
$window = [System.Windows.Markup.XamlReader]::Load($reader)

# --- Grab UI elements ---
$ui = @{}
$ui["lastUpdate"] = $window.FindName("lastUpdate")
$ui["logArea"]    = $window.FindName("logArea")
$ui["logScroll"]  = $window.FindName("logScroll")

for ($i = 0; $i -lt $global:processes.Count; $i++) {
    $ui["status_$i"]   = $window.FindName("status_$i")
    $ui["procInfo_$i"] = $window.FindName("procInfo_$i")
    $ui["cpuLabel_$i"] = $window.FindName("cpuLabel_$i")
    $ui["cpuVal_$i"]   = $window.FindName("cpuVal_$i")
    $ui["cpuBar_$i"]   = $window.FindName("cpuBar_$i")
    $ui["ramLabel_$i"] = $window.FindName("ramLabel_$i")
    $ui["ramVal_$i"]   = $window.FindName("ramVal_$i")
}

# --- State for CPU delta calculation ---
$global:prevCpu = @{}
$global:prevTime = @{}
$global:logLines = [System.Collections.Generic.List[string]]::new()
$maxLogLines = 40

function Add-LogLine($text) {
    $ts = Get-Date -Format "HH:mm:ss"
    $global:logLines.Add("[$ts] $text")
    if ($global:logLines.Count -gt $maxLogLines) {
        $global:logLines.RemoveAt(0)
    }
    $ui["logArea"].Text = ($global:logLines -join "`n")
    $ui["logScroll"].ScrollToEnd()
}

function Get-StatusColor($value, $amber, $red) {
    if ($value -ge $red)   { return "#f38ba8" }  # Red
    if ($value -ge $amber) { return "#fab387" }  # Amber
    return "#a6e3a1"                               # Green
}

# --- Refresh logic ---
function Update-Dashboard {
    $now = Get-Date

    for ($i = 0; $i -lt $global:processes.Count; $i++) {
        $cfg  = $global:processes[$i]
        $name = $cfg.name

        try {
            $procs = @(Get-Process -Name $name -ErrorAction Stop)
            $totalRamMB   = [math]::Round(($procs | Measure-Object WorkingSet64 -Sum).Sum / 1MB, 1)
            $totalCpuTime = ($procs | Measure-Object -Property CPU -Sum).Sum  # total seconds

            # CPU % via delta
            $cpuPercent = 0
            $key = $name
            if ($global:prevCpu.ContainsKey($key)) {
                $deltaTime = ($now - $global:prevTime[$key]).TotalSeconds
                if ($deltaTime -gt 0) {
                    $deltaCpu = $totalCpuTime - $global:prevCpu[$key]
                    $cpuPercent = [math]::Round(($deltaCpu / $deltaTime / $cpuCount) * 100, 1)
                    if ($cpuPercent -lt 0) { $cpuPercent = 0 }
                    if ($cpuPercent -gt 100) { $cpuPercent = 100 }
                }
            }
            $global:prevCpu[$key] = $totalCpuTime
            $global:prevTime[$key] = $now

            # Determine colors
            $cpuColor = Get-StatusColor $cpuPercent $cfg.cpu_amber $cfg.cpu_red
            $ramColor = Get-StatusColor $totalRamMB $cfg.ram_amber $cfg.ram_red

            # Worst status for the dot
            $worstColor = "#a6e3a1"
            if ($cpuPercent -ge $cfg.cpu_amber -or $totalRamMB -ge $cfg.ram_amber) {
                $worstColor = "#fab387"
            }
            if ($cpuPercent -ge $cfg.cpu_red -or $totalRamMB -ge $cfg.ram_red) {
                $worstColor = "#f38ba8"
            }

            # Update UI
            $ui["status_$i"].Fill     = [System.Windows.Media.BrushConverter]::new().ConvertFrom($worstColor)
            $ui["procInfo_$i"].Text   = "Process: $name  |  Instances: $($procs.Count)  |  PID: $(($procs | Select-Object -First 1).Id)"
            $ui["cpuLabel_$i"].Text   = "CPU: $cpuPercent %"
            $ui["cpuLabel_$i"].Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFrom($cpuColor)
            $ui["cpuVal_$i"].Text     = "amber: $($cfg.cpu_amber)% / red: $($cfg.cpu_red)%"
            $ui["ramLabel_$i"].Text   = "RAM: $totalRamMB MB"
            $ui["ramLabel_$i"].Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFrom($ramColor)
            $ui["ramVal_$i"].Text     = "amber: $($cfg.ram_amber) MB / red: $($cfg.ram_red) MB"

            # CPU bar width (percentage of parent)
            $barParent = $ui["cpuBar_$i"].Parent
            if ($barParent -and $barParent.ActualWidth -gt 0) {
                $ui["cpuBar_$i"].Width = [math]::Max(0, ($cpuPercent / 100) * $barParent.ActualWidth)
            }
            $ui["cpuBar_$i"].Background = [System.Windows.Media.BrushConverter]::new().ConvertFrom($cpuColor)

            # Log alerts
            if ($cpuPercent -ge $cfg.cpu_red) {
                Add-LogLine "ALERT: $($cfg.label) CPU at $cpuPercent%"
            }
            if ($totalRamMB -ge $cfg.ram_red) {
                Add-LogLine "ALERT: $($cfg.label) RAM at $totalRamMB MB"
            }

        } catch {
            # Process not found
            $gray = "#585b70"
            $ui["status_$i"].Fill     = [System.Windows.Media.BrushConverter]::new().ConvertFrom($gray)
            $ui["procInfo_$i"].Text   = "Process: $name  |  NOT RUNNING"
            $ui["cpuLabel_$i"].Text   = "CPU: N/A"
            $ui["cpuLabel_$i"].Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFrom($gray)
            $ui["cpuVal_$i"].Text     = ""
            $ui["ramLabel_$i"].Text   = "RAM: N/A"
            $ui["ramLabel_$i"].Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFrom($gray)
            $ui["ramVal_$i"].Text     = ""
            $ui["cpuBar_$i"].Width    = 0
        }
    }

    $ui["lastUpdate"].Text = "Last update: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  |  Refresh: every $($global:refreshSeconds)s"
}

# --- Timer ---
$timer = [System.Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromSeconds($global:refreshSeconds)
$timer.Add_Tick({ Update-Dashboard })

# --- Start ---
Add-LogLine "Config loaded: $($global:processes.Count) process(es) monitored."
Add-LogLine "Refresh interval: $($global:refreshSeconds)s | CPUs: $cpuCount"
foreach ($p in $global:processes) {
    Add-LogLine "Tracking: $($p.label) ($($p.name))"
}

$timer.Start()

# First tick immediately
Update-Dashboard

$window.ShowDialog() | Out-Null

$timer.Stop()
