# Version: 1.0.0

<#
.SYNOPSIS
    Writes the names of all files in the current folder and its subfolders to FileList.txt.

.DESCRIPTION
    Scans the current folder and all subfolders and writes the file names to FileList.txt in
    the current folder, grouped under a [folder path] header per folder. FileList.txt is
    overwritten on every run.

    Folders whose name starts with a dot (.git, .vscode, ...) are skipped. By default names
    are written without their extension.

.PARAMETER Extension
    Only list files with these extensions, with or without the dot (ps1, .txt).

.PARAMETER WithExtension
    Keep the extension in the names (report.pdf instead of report).

.PARAMETER IncludeHidden
    Also list hidden and system files.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    get-file-list.ps1
    All file names, without extensions.

.EXAMPLE
    get-file-list.ps1 -WithExtension
    All file names, with extensions.

.EXAMPLE
    get-file-list.ps1 -Extension pdf,dwg -IncludeHidden
    Only PDF and DWG files, hidden ones included.
#>
param (
    [string[]]$Extension,
    [switch]$WithExtension,
    [switch]$IncludeHidden,
    [switch]$Help
)

if ($Help) { Get-Help $PSCommandPath -Detailed; return }

# Define output file path
$outputFile = "FileList.txt"

# Clear the file if it exists
if (Test-Path $outputFile) {
    Clear-Content $outputFile
}

# Build Get-ChildItem parameters
$gciParams = @{
    Path    = "."
    Recurse = $true
    File    = $true
}
if ($IncludeHidden) {
    $gciParams.Force = $true
}

# Get all files recursively
$files = Get-ChildItem @gciParams |
    Where-Object {
        # Exclude dot-folders like .git, .vscode, .idea, etc.
        -not ($_.DirectoryName -match '\\\.[^\\]*')
    } |
    Where-Object {
        if (-not $Extension -or $Extension.Count -eq 0) {
            $true
        } else {
            $normalizedExtensions = $Extension | ForEach-Object {
                if ([string]::IsNullOrWhiteSpace($_)) {
                    $null
                } elseif ($_.StartsWith('.')) {
                    $_.ToLowerInvariant()
                } else {
                    ".{0}" -f $_.ToLowerInvariant()
                }
            } | Where-Object { $_ }

            $normalizedExtensions -contains $_.Extension.ToLowerInvariant()
        }
    } |
    Select-Object DirectoryName, @{
        Name       = "FileName"
        Expression = {
            if ($WithExtension) {
                $_.Name
            } else {
                [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
            }
        }
    }

$total = $files.Count

if ($total -eq 0) {
    "No files matched the selected options." | Out-File -Encoding UTF8 $outputFile
    Write-Host "No matching files found. Created $outputFile with a note."
    return
}

$lastDir = ""
$counter = 0

# Write-Host "Exporting $total files to $outputFile..."
# Write-Host ""

# Loop through each file and write to output file
$files | ForEach-Object {
    $counter++

    # Progress bar
    $percent = [math]::Round(($counter / $total) * 100, 2)
    Write-Progress -Activity "Exporting files..." -Status "$counter of $total ($percent%)" -PercentComplete $percent

    # Write directory header if changed
    if ($_.DirectoryName -ne $lastDir) {
        "`n[$($_.DirectoryName)]" | Out-File -Append -Encoding UTF8 $outputFile
        $lastDir = $_.DirectoryName
    }

    # Write file name
    $_.FileName | Out-File -Append -Encoding UTF8 $outputFile
}

# Clear progress bar
Write-Progress -Activity "Exporting files..." -Completed

Write-Host "File list exported to $outputFile successfully!"
