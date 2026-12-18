#Requires -Version 5.1
<#
.SYNOPSIS
    Copies the power-scripts you pick into Documents\PowerShell\power-scripts (per-user, no admin).

.DESCRIPTION
    1. Lists the scripts as new / update / up to date (from each script's "# Version:" line)
       and lets you pick which to copy (Enter = all)
    2. Copies them into <Destination>\power-scripts (your config\ folder is left alone);
       a script you edited there is saved as <name>.ps1.bak before it is overwritten
    3. Offers to copy the example PowerShell profile (yours is kept as .bak if replaced)
    4. Adds the power-scripts folder to your user PATH
    5. Sets the execution policy to RemoteSigned for the current user
    6. If PowerShell 7 is missing, offers to install it for your user with winget
    6. If PowerShell 7 is missing, offers to install it for your user with winget

    Run it again any time to update. Run from a clone, it copies from that clone;
    via `irm | iex`, it downloads the main branch.

.USAGE
    irm https://raw.githubusercontent.com/astronaut-symphony/power-scripts/main/power-scripts/install.ps1 | iex
#>
param([string]$Destination = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell'))

$ErrorActionPreference = 'Stop'
$Repo        = 'astronaut-symphony/power-scripts'
$ScriptsPath = Join-Path $Destination 'power-scripts'

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "    OK: $msg" -ForegroundColor Green }

# Never touch a developer's git working copy
if (Test-Path (Join-Path $Destination '.git')) {
    Write-Host "`n'$Destination' is a git checkout - update it with: git -C `"$Destination`" pull" -ForegroundColor Yellow
    return
}

Write-Host "`nThis will copy power-scripts into $ScriptsPath," -ForegroundColor Yellow
Write-Host "add that folder to your PATH, set the execution policy (current user) and offer to install PowerShell 7." -ForegroundColor Yellow
if ((Read-Host "Proceed? (y/N)") -notmatch '^[Yy]$') {
    Write-Host "Aborted. Nothing was changed." -ForegroundColor Red
    return
}

# --- Source: this clone, or the main branch ZIP when run via irm | iex ---
$tmpDir = $null
if ($PSScriptRoot) {
    $srcScripts = $PSScriptRoot
} else {
    Write-Step "Downloading power-scripts (main branch)..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $tmpDir = Join-Path $env:TEMP "power-scripts-$(Get-Random)"
    try {
        $zip = "$tmpDir.zip"
        Invoke-WebRequest -Uri "https://github.com/$Repo/archive/refs/heads/main.zip" -OutFile $zip -UseBasicParsing
        Expand-Archive -Path $zip -DestinationPath $tmpDir -Force
        Remove-Item $zip -Force
        $srcScripts = Join-Path (Get-ChildItem $tmpDir -Directory | Select-Object -First 1).FullName 'power-scripts'
        Write-Ok "Downloaded."
    } catch {
        Write-Host "    Download failed: $($_.Exception.Message). Nothing was changed." -ForegroundColor Red
        Remove-Item $tmpDir, "$tmpDir.zip" -Recurse -Force -ErrorAction SilentlyContinue
        return
    }
}
$srcProfile = Join-Path (Split-Path $srcScripts -Parent) 'Microsoft.PowerShell_profile.ps1'

# --- 1. Compare with what's installed, then pick scripts ---
# Version comes from a "# Version: x.y.z" line; .installed records the hash of each copied
# script, so a script edited here afterwards is detected and backed up before overwriting.
function Get-ScriptVersion($Path) {
    $m = Select-String -Path $Path -Pattern '^#\s*Version:\s*(\S+)' -List
    if ($m) { $m.Matches[0].Groups[1].Value }
}
function Test-Newer($New, $Old) {
    $n = $null; $o = $null
    if ([version]::TryParse([string]$New, [ref]$n) -and [version]::TryParse([string]$Old, [ref]$o)) { return $n -gt $o }
    return $New -ne $Old
}

$manifestPath = Join-Path $ScriptsPath '.installed'
$manifest = @{}
if (Test-Path $manifestPath) {
    $raw = Get-Content $manifestPath -Raw
    if ($raw) { $manifest = ConvertFrom-StringData $raw }
}

$scripts = @(Get-ChildItem $srcScripts -Filter '*.ps1' | Where-Object { $_.Name -ne 'install.ps1' } | Sort-Object Name | ForEach-Object {
    $it = [pscustomobject]@{
        Name = $_.Name; Src = $_.FullName; Dst = (Join-Path $ScriptsPath $_.Name)
        SrcHash = (Get-FileHash $_.FullName).Hash; Version = (Get-ScriptVersion $_.FullName)
        Status = 'new'; Modified = $false
    }
    if (Test-Path $it.Dst) {
        $dstHash = (Get-FileHash $it.Dst).Hash
        $dstVer  = Get-ScriptVersion $it.Dst
        # Not what we last installed (or no record, from the old installer) and not the new copy either
        $it.Modified = ($dstHash -ne $it.SrcHash) -and ($dstHash -ne $manifest[$it.Name])
        if ($dstHash -eq $it.SrcHash)                { $it.Status = 'up to date' }
        elseif (Test-Newer $it.Version $dstVer)      { $it.Status = 'update'; $it.Version = "$dstVer -> $($it.Version)" }
        else                                         { $it.Status = 'changed' }
    }
    $it
})

Write-Step "Available scripts:"
$colors = @{ 'new' = 'Cyan'; 'update' = 'Yellow'; 'changed' = 'Yellow'; 'up to date' = 'DarkGray' }
for ($i = 0; $i -lt $scripts.Count; $i++) {
    $s = $scripts[$i]
    $note = if ($s.Modified) { ' (edited here, will be backed up)' } else { '' }
    Write-Host ("    {0,2}. {1,-30} {2,-16} {3}{4}" -f ($i + 1), $s.Name, $s.Version, $s.Status, $note) -ForegroundColor $colors[$s.Status]
}
$picked = @()
while (-not $picked) {
    $answer = (Read-Host "`n    Scripts to copy (e.g. 1,3,5; Enter = all)").Trim()
    if (-not $answer) { $picked = $scripts; break }
    $nums = $answer -split '[,;\s]+' | Where-Object { $_ }
    $bad  = $nums | Where-Object { $_ -notmatch '^\d+$' -or [int]$_ -lt 1 -or [int]$_ -gt $scripts.Count }
    if ($bad) { Write-Host "    Unknown choice: $($bad -join ', ')" -ForegroundColor Yellow; continue }
    $picked = $nums | Sort-Object { [int]$_ } -Unique | ForEach-Object { $scripts[[int]$_ - 1] }
}

# --- 2. Copy ---
Write-Step "Copying into $ScriptsPath ..."
New-Item -ItemType Directory -Path $ScriptsPath -Force | Out-Null
$copied = 0
foreach ($s in $picked) {
    if ($s.Status -ne 'up to date') {
        if ($s.Modified) {
            Copy-Item $s.Dst "$($s.Dst).bak" -Force
            Write-Host "    ! $($s.Name) was edited here - your copy is saved as $($s.Name).bak" -ForegroundColor Yellow
        }
        Copy-Item $s.Src $ScriptsPath -Force
        Write-Host "    + $($s.Name)"
        $copied++
    }
    $manifest[$s.Name] = $s.SrcHash
}
$manifest.GetEnumerator() | Sort-Object Key | ForEach-Object { "$($_.Key)=$($_.Value)" } | Set-Content $manifestPath
# Leftovers of the old release-based installer; the old profile would keep running its update check
'install.ps1', 'PowerScripts.Update.ps1', 'version.txt', 'uninstall.ps1', 'setup-context-menu.ps1', 'Register-ContextMenuScript.ps1', '.update-check-cache', '.update-snooze-cache', '.profile-seen' |
    ForEach-Object { Remove-Item (Join-Path $ScriptsPath $_) -Force -ErrorAction SilentlyContinue }
Write-Ok "$copied script(s) copied, $(@($picked).Count - $copied) already up to date."

# --- 3. Profile (never overwritten without asking) ---
$dstProfile = Join-Path $Destination 'Microsoft.PowerShell_profile.ps1'
if (Test-Path $srcProfile) {
    Write-Step "PowerShell profile..."
    if (-not (Test-Path $dstProfile)) {
        if ((Read-Host "    Copy the example profile (git-aware prompt)? (y/N)") -match '^[Yy]$') {
            Copy-Item $srcProfile $dstProfile
            Write-Ok "Profile copied."
        } else {
            Write-Host "    Skipped." -ForegroundColor DarkGray
        }
    } elseif ((Get-FileHash $dstProfile).Hash -eq (Get-FileHash $srcProfile).Hash) {
        Write-Ok "Profile already up to date."
    } elseif ((Read-Host "    Replace your profile with the example one? Yours is saved as .bak. (y/N)") -match '^[Yy]$') {
        Copy-Item $dstProfile "$dstProfile.bak" -Force
        Copy-Item $srcProfile $dstProfile -Force
        Write-Ok "Profile replaced (old one saved as Microsoft.PowerShell_profile.ps1.bak)."
    } else {
        Write-Ok "Keeping your own profile."
    }
}
if ($tmpDir) { Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }

# --- 4. PATH ---
Write-Step "Adding power-scripts folder to PATH..."
$currentPath = [Environment]::GetEnvironmentVariable('PATH', 'User')
if (-not (($currentPath -split ';') -contains $ScriptsPath)) {
    [Environment]::SetEnvironmentVariable('PATH', (($currentPath, $ScriptsPath | Where-Object { $_ }) -join ';'), 'User')
    Write-Ok "Added $ScriptsPath to PATH."
} else {
    Write-Ok "Already on PATH."
}

# --- 5. Execution policy ---
Write-Step "Setting execution policy..."
$currentPolicy = Get-ExecutionPolicy -Scope CurrentUser
if ($currentPolicy -eq 'Restricted' -or $currentPolicy -eq 'Undefined' -or $currentPolicy -eq 'AllSigned') {
    Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force
    Write-Ok "Execution policy set to RemoteSigned for CurrentUser."
} else {
    Write-Ok "Execution policy already permissive ($currentPolicy)."
}

# --- 6. PowerShell 7 (optional) ---
Write-Step "PowerShell 7..."
if (Get-Command pwsh -ErrorAction SilentlyContinue) {
    Write-Ok "Already installed."
} elseif (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "    Not installed, and winget is missing. Get it from https://aka.ms/powershell-release?tag=stable" -ForegroundColor Yellow
} elseif ((Read-Host "    The scripts are written for PowerShell 7. Install it for your user (no admin)? (y/N)") -match '^[Yy]$') {
    winget install --id Microsoft.PowerShell --exact --source winget --scope user --accept-source-agreements --accept-package-agreements --disable-interactivity
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "PowerShell 7 installed."
        Write-Host "    To make it the default in Windows Terminal (used by 'Open in Terminal'):" -ForegroundColor Cyan
        Write-Host "      1. Open Terminal and press Ctrl+, (Settings)"
        Write-Host "      2. Startup -> Default profile -> pick 'PowerShell' (not 'Windows PowerShell')"
        Write-Host "      3. Click Save"
    }
    else { Write-Host "    winget failed (exit code $LASTEXITCODE). Try: winget install --id Microsoft.PowerShell -e --scope user" -ForegroundColor Yellow }
} else {
    Write-Host "    Skipped." -ForegroundColor DarkGray
}

Write-Host "`nDone! Restart your terminal.`n" -ForegroundColor Green
