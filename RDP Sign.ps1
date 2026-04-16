Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

# ===== FORM =====
$form = New-Object System.Windows.Forms.Form
$form.Text = "RDP Signing Tool"
$form.Size = New-Object System.Drawing.Size(700,400)
$form.StartPosition = "CenterScreen"
$form.AutoScaleMode = "Dpi"

# ===== FILE SELECTION =====
$labelFile = New-Object System.Windows.Forms.Label
$labelFile.Text = "Select RDP File(s):"
$labelFile.Location = "10,20"
$form.Controls.Add($labelFile)

$textFile = New-Object System.Windows.Forms.TextBox
$textFile.Location = "150,18"
$textFile.Size = "400,20"
$form.Controls.Add($textFile)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = "Browse"
$btnBrowse.Location = "560,16"
$form.Controls.Add($btnBrowse)

$fileDialog = New-Object System.Windows.Forms.OpenFileDialog
$fileDialog.Filter = "RDP Files (*.rdp)|*.rdp"
$fileDialog.Multiselect = $true

$btnBrowse.Add_Click({
    if ($fileDialog.ShowDialog() -eq "OK") {
        $textFile.Text = ($fileDialog.FileNames -join "; ")
    }
})

# ===== CERT DROPDOWN =====
$labelCert = New-Object System.Windows.Forms.Label
$labelCert.Text = "Select Certificate:"
$labelCert.Location = "10,60"
$form.Controls.Add($labelCert)

$comboCert = New-Object System.Windows.Forms.ComboBox
$comboCert.Location = "150,58"
$comboCert.Size = "500,20"
$form.Controls.Add($comboCert)

# ===== LOAD CERTS =====
$allCerts = Get-ChildItem Cert:\CurrentUser\My, Cert:\LocalMachine\My |
Where-Object { $_.HasPrivateKey }

foreach ($cert in $allCerts) {
    
    $isValid = $cert.EnhancedKeyUsageList.FriendlyName -contains "Code Signing"

    if ($isValid) {
        $comboCert.Items.Add("✅ $($cert.Subject) | $($cert.Thumbprint)")
    } else {
        $comboCert.Items.Add("⚠ $($cert.Subject) | $($cert.Thumbprint)")
    }
}

if ($comboCert.Items.Count -gt 0) {
    $comboCert.SelectedIndex = 0
} else {
    $comboCert.Items.Add("No certificates found")
}

# ===== SIGN BUTTON =====
$btnSign = New-Object System.Windows.Forms.Button
$btnSign.Text = "Sign Selected"
$btnSign.Size = "120,30"
$btnSign.Location = "280,100"
$form.Controls.Add($btnSign)

# ===== OUTPUT BOX =====
$outputBox = New-Object System.Windows.Forms.TextBox
$outputBox.Multiline = $true
$outputBox.ScrollBars = "Vertical"
$outputBox.Location = "10,150"
$outputBox.Size = "660,200"
$form.Controls.Add($outputBox)

# ===== SIGN LOGIC =====
$btnSign.Add_Click({

    $files = $textFile.Text -split "; "

    if ($files.Count -eq 0 -or $files[0] -eq "") {
        $outputBox.AppendText("No RDP file selected`r`n")
        return
    }

    if (-not $comboCert.SelectedItem -or $comboCert.SelectedItem -match "No certificates") {
        $outputBox.AppendText("No valid certificate selected`r`n")
        return
    }

    # Extract thumbprint
    $selected = $comboCert.SelectedItem.ToString()
    $thumb = ($selected -split "\|")[1].Trim()

    # ===== GET SCRIPT DIRECTORY (ROBUST) =====
    if ($PSScriptRoot) {
        $scriptDir = $PSScriptRoot
    } elseif ($MyInvocation.MyCommand.Path) {
        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    } else {
        $scriptDir = Get-Location
    }

    $rdpSignPath = Join-Path $scriptDir "rdpsign.exe"

    if (!(Test-Path $rdpSignPath)) {
        $outputBox.AppendText("rdpsign.exe not found in: $scriptDir`r`n")
        return
    }

    $outputBox.AppendText("Using: $selected`r`n")
    $outputBox.AppendText("rdpsign path: $rdpSignPath`r`n")
    $outputBox.AppendText("--------------------------------`r`n")

    foreach ($file in $files) {

        if (!(Test-Path $file)) {
            $outputBox.AppendText("Invalid file: $file`r`n")
            continue
        }

        $outputBox.AppendText("Signing: $file ... ")

        & $rdpSignPath /sha256 $thumb "$file"

        if ($LASTEXITCODE -eq 0) {
            $outputBox.AppendText("SUCCESS`r`n")
        } else {
            $outputBox.AppendText("FAILED (ExitCode: $LASTEXITCODE)`r`n")
        }
    }

    $outputBox.AppendText("--------------------------------`r`nDone.`r`n")
})

# ===== SHOW FORM =====
[void]$form.ShowDialog()