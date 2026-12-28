Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Speech

[System.Windows.Forms.Application]::EnableVisualStyles()

# Main Window
$form = New-Object System.Windows.Forms.Form
$form.Text = "TECH365 - Hardware & Laptop Diagnostic Suite"
$form.Size = New-Object System.Drawing.Size(920, 620)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::FromArgb(18, 22, 30)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

# Header Panel
$header = New-Object System.Windows.Forms.Panel
$header.Dock = "Top"
$header.Height = 70
$header.BackColor = [System.Drawing.Color]::FromArgb(28, 35, 48)

$title = New-Object System.Windows.Forms.Label
$title.Text = "TECH365 DIAGNOSTIC UI"
$title.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
$title.ForeColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
$title.Location = New-Object System.Drawing.Point(20, 12)
$title.AutoSize = $true

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "PC Config • SSD/HDD Health • Battery • Wi-Fi/BT • Speaker • Screen • Keyboard"
$subtitle.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(170, 185, 205)
$subtitle.Location = New-Object System.Drawing.Point(22, 44)
$subtitle.AutoSize = $true

$header.Controls.Add($title)
$header.Controls.Add($subtitle)
$form.Controls.Add($header)

# Left Button Sidebar
$sidebar = New-Object System.Windows.Forms.Panel
$sidebar.Location = New-Object System.Drawing.Point(15, 88)
$sidebar.Size = New-Object System.Drawing.Size(230, 470)
$sidebar.BackColor = [System.Drawing.Color]::FromArgb(24, 30, 42)

# Output Box (Right Side)
$output = New-Object System.Windows.Forms.RichTextBox
$output.Location = New-Object System.Drawing.Point(260, 88)
$output.Size = New-Object System.Drawing.Size(630, 420)
$output.BackColor = [System.Drawing.Color]::FromArgb(12, 15, 22)
$output.ForeColor = [System.Drawing.Color]::FromArgb(226, 232, 240)
$output.Font = New-Object System.Drawing.Font("Consolas", 10)
$output.ReadOnly = $true
$output.BorderStyle = "None"

# Status Label
$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(260, 520)
$status.Size = New-Object System.Drawing.Size(630, 35)
$status.ForeColor = [System.Drawing.Color]::FromArgb(74, 222, 128)
$status.Text = "Ready. Click 'Run Full Scan' or select any test."

$form.Controls.Add($sidebar)
$form.Controls.Add($output)
$form.Controls.Add($status)

function Add-SidebarButton($text, $y, $accentColor, $action) {
    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = $text
    $btn.Location = New-Object System.Drawing.Point(15, $y)
    $btn.Size = New-Object System.Drawing.Size(200, 42)
    $btn.FlatStyle = "Flat"
    $btn.FlatAppearance.BorderSize = 0
    $btn.BackColor = $accentColor
    $btn.ForeColor = [System.Drawing.Color]::White
    $btn.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $btn.Add_Click($action)
    $sidebar.Controls.Add($btn)
}

function Get-ConfigText {
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $os = Get-CimInstance Win32_OperatingSystem
    $gpus = (Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ", "
    $ram = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
    $bios = Get-CimInstance Win32_BIOS

    return @"
=== SYSTEM CONFIGURATION ===
Manufacturer : $($cs.Manufacturer)
Model        : $($cs.Model)
Serial/BIOS  : $($bios.SerialNumber) | $($bios.SMBIOSBIOSVersion)
OS           : $($os.Caption) ($($os.OSArchitecture))
CPU          : $($cpu.Name)
RAM          : $ram GB
GPU          : $gpus
"@
}

function Get-StorageText {
    $disks = Get-PhysicalDisk | ForEach-Object {
        $sizeGB = [math]::Round($_.Size / 1GB, 2)
        "- $($_.FriendlyName) | $($_.MediaType) | $sizeGB GB | Health: $($_.HealthStatus) | Bus: $($_.BusType)"
    }
    return "=== STORAGE HEALTH (HDD/SSD) ===`n" + ($disks -join "`n")
}

function Get-NetworkText {
    $net = Get-NetAdapter | Where-Object { $_.InterfaceDescription -match "Wi-Fi|Wireless|Bluetooth|Ethernet" } | ForEach-Object {
        "- $($_.Name) | $($_.InterfaceDescription) | Status: $($_.Status) | Mac: $($_.MacAddress)"
    }
    return "=== WI-FI, BLUETOOTH & LAN ===`n" + ($net -join "`n")
}

function Get-BatteryText {
    $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    if (-not $bat) {
        return "=== BATTERY HEALTH ===`nDesktop PC detected (No Battery)."
    }
    $reportPath = "$env:USERPROFILE\Desktop\TECH365_BatteryReport.html"
    powercfg /batteryreport /output $reportPath | Out-Null
    $charge = ($bat | Select-Object -First 1).EstimatedChargeRemaining
    return @"
=== BATTERY HEALTH (LAPTOP) ===
Charge Remaining : $charge%
HTML Report      : $reportPath
"@
}

# Screen Dead-Pixel Test Window
function Show-ScreenTest {
    $colors = @("Black", "White", "Red", "Green", "Blue", "Yellow")
    $idx = 0

    $screenForm = New-Object System.Windows.Forms.Form
    $screenForm.FormBorderStyle = "None"
    $screenForm.WindowState = "Maximized"
    $screenForm.TopMost = $true
    $screenForm.BackColor = [System.Drawing.Color]::FromName($colors[$idx])

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "TECH365 Screen Test: Click / Space for next color | ESC to exit"
    $lbl.ForeColor = [System.Drawing.Color]::Gray
    $lbl.BackColor = [System.Drawing.Color]::Transparent
    $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
    $lbl.Location = New-Object System.Drawing.Point(30, 30)
    $lbl.AutoSize = $true
    $screenForm.Controls.Add($lbl)

    $nextColor = {
        $script:idx++
        if ($script:idx -ge $colors.Count) {
            $screenForm.Close()
        } else {
            $screenForm.BackColor = [System.Drawing.Color]::FromName($colors[$script:idx])
        }
    }

    $screenForm.Add_MouseDown($nextColor)
    $screenForm.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq "Escape") { $screenForm.Close() }
        elseif ($e.KeyCode -eq "Space" -or $e.KeyCode -eq "Enter") { & $nextColor }
    })
    $screenForm.ShowDialog() | Out-Null
}

# Keyboard Test Window
function Show-KeyboardTest {
    $kbForm = New-Object System.Windows.Forms.Form
    $kbForm.Text = "TECH365 Keyboard Tester"
    $kbForm.Size = New-Object System.Drawing.Size(700, 350)
    $kbForm.StartPosition = "CenterScreen"
    $kbForm.BackColor = [System.Drawing.Color]::FromArgb(20, 24, 33)
    $kbForm.ForeColor = [System.Drawing.Color]::White
    $kbForm.KeyPreview = $true

    $info = New-Object System.Windows.Forms.Label
    $info.Text = "Koi bhi key dabayein (test karne ke liye). Tested keys neeche dikhengi:"
    $info.Location = New-Object System.Drawing.Point(20, 20)
    $info.Size = New-Object System.Drawing.Size(640, 30)
    $kbForm.Controls.Add($info)

    $box = New-Object System.Windows.Forms.TextBox
    $box.Location = New-Object System.Drawing.Point(20, 60)
    $box.Size = New-Object System.Drawing.Size(645, 220)
    $box.Multiline = $true
    $box.ReadOnly = $true
    $box.BackColor = [System.Drawing.Color]::FromArgb(12, 15, 22)
    $box.ForeColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
    $box.Font = New-Object System.Drawing.Font("Consolas", 12)
    $kbForm.Controls.Add($box)

    $kbForm.Add_KeyDown({
        param($s, $e)
        $line = "[$(Get-Date -Format 'HH:mm:ss')] Key: $($e.KeyCode) | Value: $($e.KeyValue)"
        $box.AppendText($line + [Environment]::NewLine)
        $e.Handled = $true
    })
    $kbForm.ShowDialog() | Out-Null
}

# Buttons
Add-SidebarButton "Run Full Scan" 15 ([System.Drawing.Color]::FromArgb(2, 132, 199)) {
    $status.Text = "Scanning hardware..."
    $output.Text = (Get-ConfigText) + "`n`n" + (Get-StorageText) + "`n`n" + (Get-BatteryText) + "`n`n" + (Get-NetworkText)
    $status.Text = "Full scan complete."
}

Add-SidebarButton "PC Config" 70 ([System.Drawing.Color]::FromArgb(51, 65, 85)) {
    $output.Text = Get-ConfigText
}

Add-SidebarButton "SSD / HDD Health" 125 ([System.Drawing.Color]::FromArgb(51, 65, 85)) {
    $output.Text = Get-StorageText
}

Add-SidebarButton "Battery Report" 180 ([System.Drawing.Color]::FromArgb(51, 65, 85)) {
    $txt = Get-BatteryText
    $output.Text = $txt
    $path = "$env:USERPROFILE\Desktop\TECH365_BatteryReport.html"
    if (Test-Path $path) { Start-Process $path }
}

Add-SidebarButton "Wi-Fi & Bluetooth" 235 ([System.Drawing.Color]::FromArgb(51, 65, 85)) {
    $output.Text = Get-NetworkText
}

Add-SidebarButton "Speaker Test" 290 ([System.Drawing.Color]::FromArgb(22, 163, 74)) {
    $status.Text = "Playing speaker test..."
    $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
    $synth.Speak("TECH 365 audio check. Left and right speakers are working.")
    [console]::beep(1000, 300)
    $status.Text = "Speaker test finished."
}

Add-SidebarButton "Screen Test" 345 ([System.Drawing.Color]::FromArgb(217, 119, 6)) {
    Show-ScreenTest
}

Add-SidebarButton "Keyboard Test" 400 ([System.Drawing.Color]::FromArgb(147, 51, 234)) {
    Show-KeyboardTest
}

$form.ShowDialog() | Out-Null
