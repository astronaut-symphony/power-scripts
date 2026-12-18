# Version: 1.0.0

<#
.SYNOPSIS
    Finds files that share the same name in the current folder and its subfolders.

.DESCRIPTION
    Scans the current folder and all subfolders and lists every name that appears more than
    once, with the full path of each copy. The extension is ignored, so "report.pdf" and
    "report.docx" count as the same name. Hidden files are skipped.

    Nothing is changed or deleted; the script only reports.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    duplicate-file-check.ps1
    Lists the duplicate names under the current folder.
#>
param([switch]$Help)

if ($Help) { Get-Help $PSCommandPath -Detailed; return }

# Get all files in the current and subdirectories
$files = Get-ChildItem -Path . -Recurse -File

# Create a hashtable to track file names (without extensions)
$fileNames = @{}

# Loop through each file and check for duplicates
$files | ForEach-Object {
    # Get the file name without the extension
    $fileNameWithoutExtension = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)

    # If the file name already exists in the hashtable, it's a duplicate
    If ($fileNames.ContainsKey($fileNameWithoutExtension)) {
        # Add the current file to the list of duplicates for this name
        $fileNames[$fileNameWithoutExtension] += $_.FullName
    }
    Else {
        # Otherwise, add the file name to the hashtable
        $fileNames[$fileNameWithoutExtension] = @($_.FullName)
    }
}

# Flag to track if any duplicates are found
$foundDuplicates = $false

# Output any duplicates found
$fileNames.GetEnumerator() | ForEach-Object {
    If ($_.Value.Count -gt 1) {
        Write-Host "Duplicate files found for '$($_.Key)':"
        $_.Value | ForEach-Object { Write-Host "  $_" }
        $foundDuplicates = $true
    }
}

# If no duplicates were found, print a summary message
If (-not $foundDuplicates) {
    Write-Host "No duplicate files found."
}
