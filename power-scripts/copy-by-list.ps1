# Version: 1.0.0

<#
.SYNOPSIS
    Copies files from the current folder to another folder, picked by a list of names.

.DESCRIPTION
    Opens a window where you paste a list of file names (one per line; commas, semicolons
    and tabs also separate names, so a column copied from Excel works). A name matches with
    or without its extension. Then pick the destination folder.

    Options in the window:
      - Also search in subfolders: look below the current folder too.
      - Include names with a suffix: "A-101" also matches "A-101_IFC.pdf", "A-101 (1).pdf",
        "A-101-rev2.dwg" (name followed by space, _, ., ( or -).

    If files already exist in the destination you choose: overwrite, skip, or cancel. When
    the same file name is found in more than one subfolder, only the newest is copied.

    At the end a report lists what was copied, skipped, not found, failed and the
    duplicates that were left out. Source files are never moved or changed.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    copy-by-list.ps1
    Run it inside the source folder, paste the names, pick the destination.
#>
param([switch]$Help)

if ($Help) { Get-Help $PSCommandPath -Detailed; return }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Fix blurry windows on screens with 125% / 150% scaling
# (must run before any window is created)
Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class Dpi {
    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();
}
'@
[void][Dpi]::SetProcessDPIAware()

[System.Windows.Forms.Application]::EnableVisualStyles()

# Source folder = current PowerShell location
$source = (Get-Location).ProviderPath

# ================= Input window =================
$form = New-Object System.Windows.Forms.Form
$form.SuspendLayout()
$form.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
$form.AutoScaleMode = "Dpi"
$form.Text = "Copy Files by List"
$form.ClientSize = New-Object System.Drawing.Size(560, 480)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.TopMost = $true

$lblSource = New-Object System.Windows.Forms.Label
$lblSource.Text = "Source folder: $source"
$lblSource.AutoEllipsis = $true
$lblSource.SetBounds(10, 10, 540, 18)

$lblInfo = New-Object System.Windows.Forms.Label
$lblInfo.Text = "Paste the list of file names (one per line):"
$lblInfo.SetBounds(10, 32, 540, 18)

$txt = New-Object System.Windows.Forms.TextBox
$txt.Multiline = $true
$txt.AcceptsReturn = $true
$txt.WordWrap = $false
$txt.ScrollBars = "Both"
$txt.MaxLength = 0
$txt.Font = New-Object System.Drawing.Font("Consolas", 10)
$txt.SetBounds(10, 55, 540, 330)

$chkSub = New-Object System.Windows.Forms.CheckBox
$chkSub.Text = "Also search in subfolders"
$chkSub.SetBounds(10, 392, 400, 22)

$chkSuffix = New-Object System.Windows.Forms.CheckBox
$chkSuffix.Text = "Include names with a suffix (e.g. _IFC)"
$chkSuffix.SetBounds(10, 416, 400, 22)

$btnOk = New-Object System.Windows.Forms.Button
$btnOk.Text = "Copy..."
$btnOk.SetBounds(370, 445, 85, 28)
$btnOk.DialogResult = [System.Windows.Forms.DialogResult]::OK

$btnCancel = New-Object System.Windows.Forms.Button
$btnCancel.Text = "Cancel"
$btnCancel.SetBounds(465, 445, 85, 28)
$btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel

$form.Controls.AddRange(@($lblSource, $lblInfo, $txt, $chkSub, $chkSuffix, $btnOk, $btnCancel))
$form.ResumeLayout($false)
$form.PerformLayout()
$form.CancelButton = $btnCancel
$form.Add_Shown({ $form.Activate(); $txt.Focus() })

if ($form.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }

$names = @($txt.Text -split "[\r\n\t;,]+" |
    ForEach-Object { $_.Trim().Trim('"').Trim() } |
    Where-Object { $_ } |
    Select-Object -Unique)

if ($names.Count -eq 0) {
    [void][System.Windows.Forms.MessageBox]::Show("The file name list is empty.", "Info")
    return
}

# ================= Select destination folder =================
$owner = New-Object System.Windows.Forms.Form
$owner.TopMost = $true

$dialog = New-Object System.Windows.Forms.FolderBrowserDialog
$dialog.Description = "Select the destination folder"
$dialog.ShowNewFolderButton = $true

if ($dialog.ShowDialog($owner) -ne [System.Windows.Forms.DialogResult]::OK) { return }
$dest = $dialog.SelectedPath

if ($dest.TrimEnd('\') -eq $source.TrimEnd('\')) {
    [void][System.Windows.Forms.MessageBox]::Show("The destination is the same as the source folder.", "Info")
    return
}

# ================= Find files =================
$files = @(Get-ChildItem -LiteralPath $source -File -Recurse:($chkSub.Checked) |
    Where-Object { $_.DirectoryName -ne $dest } |
    Sort-Object LastWriteTime -Descending)

$toCopy   = [ordered]@{}
$notFound = @()
$dupes    = @()

foreach ($name in $names) {
    $pattern = '^' + [regex]::Escape($name) + '[ _.(\-]'
    $found = @($files | Where-Object {
        $_.Name -eq $name -or
        $_.BaseName -eq $name -or
        ($chkSuffix.Checked -and $_.BaseName -match $pattern)
    })

    if ($found.Count -eq 0) { $notFound += $name; continue }

    foreach ($f in $found) {
        if (-not $toCopy.Contains($f.Name)) {
            $toCopy[$f.Name] = $f
        } elseif ($toCopy[$f.Name].FullName -ne $f.FullName) {
            # Same name in another subfolder: the newest file is used
            $dupes += $f.FullName
        }
    }
}

# ================= Check existing files =================
$overwrite = $false
$existing = @($toCopy.Keys | Where-Object { Test-Path -LiteralPath (Join-Path $dest $_) })

if ($existing.Count -gt 0) {
    $answer = [System.Windows.Forms.MessageBox]::Show(
        $owner,
        "$($existing.Count) file(s) already exist in the destination. Overwrite?`r`n`r`nYes = overwrite, No = skip, Cancel = abort",
        "Confirm", "YesNoCancel", "Question")
    if ($answer -eq "Cancel") { return }
    $overwrite = ($answer -eq "Yes")
}

# ================= Copy =================
$copied  = @()
$skipped = @()
$failed  = @()

foreach ($f in $toCopy.Values) {
    $target = Join-Path $dest $f.Name
    if ((Test-Path -LiteralPath $target) -and -not $overwrite) {
        $skipped += $f.Name
        continue
    }
    try {
        Copy-Item -LiteralPath $f.FullName -Destination $target -Force -ErrorAction Stop
        $copied += $f.Name
    } catch {
        $failed += "$($f.Name) : $($_.Exception.Message)"
    }
}

# ================= Report =================
$report = @(
    "Names in list : $($names.Count)"
    "Files copied  : $($copied.Count)"
    "Skipped       : $($skipped.Count)"
    "Not found     : $($notFound.Count)"
    "Failed        : $($failed.Count)"
    "Destination   : $dest"
)
if ($notFound.Count) { $report += "", "--- NOT FOUND ---"; $report += $notFound }
if ($failed.Count)   { $report += "", "--- FAILED ---"; $report += $failed }
if ($skipped.Count)  { $report += "", "--- SKIPPED (already exists) ---"; $report += $skipped }
if ($dupes.Count)    { $report += "", "--- DUPLICATES IN SUBFOLDERS (not copied) ---"; $report += $dupes }
if ($copied.Count)   { $report += "", "--- COPIED ---"; $report += $copied }

$result = New-Object System.Windows.Forms.Form
$result.SuspendLayout()
$result.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
$result.AutoScaleMode = "Dpi"
$result.Text = "Copy Result"
$result.ClientSize = New-Object System.Drawing.Size(600, 420)
$result.StartPosition = "CenterScreen"
$result.TopMost = $true

$out = New-Object System.Windows.Forms.TextBox
$out.Multiline = $true
$out.ReadOnly = $true
$out.WordWrap = $false
$out.ScrollBars = "Both"
$out.Dock = "Fill"
$out.Font = New-Object System.Drawing.Font("Consolas", 10)
$out.Text = $report -join "`r`n"
$out.Select(0, 0)

$result.Controls.Add($out)
$result.ResumeLayout($false)
$result.PerformLayout()
[void]$result.ShowDialog()