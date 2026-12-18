# PowerShell Script Collection

A personal collection of PowerShell scripts to automate repetitive tasks and manage files. Take the ones you need, set up only what you want.

## Scripts

| Script | What it does |
|---|---|
| `duplicate-file-check.ps1` | Lists files with the same name (ignoring extension) in the current folder and subfolders |
| `get-file-list.ps1` | Writes the file names in the current folder to a list (`-WithExtension`, `-Extension`, `-IncludeHidden`) |
| `copy-by-list.ps1` | Copies files picked by a pasted list of names to another folder (window-based; optional subfolders and suffix matching) |
| `rename-files.ps1` | Batch-renames files from a mapping list (`list.txt`); default excludes live in `config\` next to the script |
| `split-pdf.ps1` | Splits a PDF into one file per page (installs the `PSWritePDF` module on first use) |
| `image-to-pdf.ps1` | Turns the images in the current folder into PDFs (`-PaperSize A3/A4/A5`, `-Landscape`) |
| `excel-to-pdf.ps1` | Converts Excel workbooks to PDF, one PDF per workbook (needs Microsoft Excel) |
| `generate-replace-autocad.ps1` | Generates an AutoCAD LISP for batch text replacement |

Every script has built-in help: `split-pdf.ps1 -Help` (or `Get-Help split-pdf.ps1 -Full`). They work on the **current folder**: right-click inside the folder → **Open in Terminal** (Windows 10: Shift + right-click → *Open PowerShell window here*), then type the script name, e.g. `split-pdf.ps1`.

> **Note:** "Open in Terminal" opens Windows Terminal's default profile, which is usually Windows PowerShell 5.1. The scripts are written for PowerShell 7, so make PowerShell 7 the default (see [PowerShell 7](#powershell-7) below), or type `pwsh` first.

## Install

### Option A: installer

Open PowerShell and run (run it again any time to update):

```powershell
irm https://raw.githubusercontent.com/astronaut-symphony/power-scripts/main/power-scripts/install.ps1 | iex
```

It asks which scripts you want, copies them to `Documents\PowerShell\power-scripts`, offers to copy the example profile (yours is saved as `.bak` if you replace it), adds that folder to your user `PATH`, sets the execution policy to `RemoteSigned` for your user and, if PowerShell 7 is missing, offers to install it for your user. No admin rights needed.

### Option B: manual

Download the `.ps1` files you want and put them anywhere. To run scripts, you may need once:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

To call them by name from any folder, add their folder to your user `PATH`.

## Optional setup

### PowerShell 7

The scripts are written for PowerShell 7. The installer offers to install it; to do it yourself:

```powershell
winget install --id Microsoft.PowerShell -e --scope user
```

Then make it the default in Windows Terminal, so **Open in Terminal** starts PowerShell 7:

1. Open Terminal and press `Ctrl+,` (Settings).
2. **Startup → Default profile** → pick **PowerShell** (not *Windows PowerShell*). If it isn't listed yet, close and reopen Terminal.
3. Click **Save**.

### Profile

`Microsoft.PowerShell_profile.ps1` is an example profile with a git-aware prompt. Copy it to the path in `$PROFILE` if you want it.

## Update

Run the installer again: it lists each script as **new**, **update** (with old -> new version) or **up to date**, and only copies what changed. A script you edited in the install folder is saved as `<name>.ps1.bak` before being overwritten. Or `git pull` if you cloned the repo.

## Uninstall

1. Delete the `power-scripts` folder.
2. Remove it from your user `PATH` (*Settings → System → About → Advanced system settings → Environment Variables*).
3. If an older version set up the "Power Script" right-click menu, remove it:
   ```powershell
   Remove-Item 'HKCU:\Software\Classes\Directory\Background\shell\PowerScripts' -Recurse
   ```

## Contributing

Every script starts with a `# Version: x.y.z` line; bump it when you change the script, so the installer offers the update. Fork this repo, create a branch (`git checkout -b feat/feature-name`), commit, push and open a pull request.

## License

This repository is intended for personal use and experimentation. You're free to adapt it to your own workflows.
