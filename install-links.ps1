<#
.SYNOPSIS
    Deploys dotfiles on Windows using NTFS Directory Junctions and loader stubs.
    This provides a true "live link" setup (like Linux symlinks) with zero copy/sync needed.
    Does NOT require Administrator privileges.
#>
param(
    [switch]$InstallModules
)

$ErrorActionPreference = 'Stop'
$dotfiles = $PSScriptRoot

Write-Host "`n⚡ Deploying live dotfile junctions on Windows from: $dotfiles" -ForegroundColor Cyan

function Link-Directory {
    param(
        [string]$Target,
        [string]$Link,
        [string]$Name
    )

    if (-not (Test-Path $Target)) {
        Write-Warning "Target path '$Target' does not exist in repository. Skipping $Name."
        return
    }

    $parent = Split-Path -Parent $Link
    if (-not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    if (Test-Path $Link) {
        $item = Get-Item -LiteralPath $Link -Force
        $isReparse = [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        
        if ($isReparse) {
            # Check if it already targets our destination
            if ($item.Target -eq $Target -or $item.LinkTarget -eq $Target) {
                Write-Host "  ✓ $Name is already linked -> $Target" -ForegroundColor Green
                return
            } else {
                Write-Host "  Replacing existing reparse point for $Name..." -ForegroundColor Yellow
                Remove-Item -LiteralPath $Link -Force
            }
        } else {
            # Existing real directory - back it up safely
            $backupPath = "${Link}.backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
            Write-Host "  Backing up existing $Name directory to $backupPath..." -ForegroundColor Yellow
            Rename-Item -LiteralPath $Link -NewName (Split-Path -Leaf $backupPath)
        }
    }

    New-Item -ItemType Junction -Path $Link -Target $Target -Force | Out-Null
    Write-Host "  ✓ $Name linked -> $Link" -ForegroundColor Green
}

# 1. Alacritty (Shared)
Link-Directory -Target "$dotfiles\alacritty" -Link "$env:APPDATA\alacritty" -Name "Alacritty"

# 2. Herdr (Shared - runtime sockets live in %APPDATA%\herdr, so we sync config.toml)
$herdrDest = "$env:APPDATA\herdr"
if (-not (Test-Path $herdrDest)) { New-Item -ItemType Directory -Path $herdrDest -Force | Out-Null }
Copy-Item "$dotfiles\herdr\config.toml" "$herdrDest\config.toml" -Force
Write-Host "  ✓ Herdr config updated -> $herdrDest\config.toml" -ForegroundColor Green

# 3. Neovim (Shared)
Link-Directory -Target "$dotfiles\nvim" -Link "$env:LOCALAPPDATA\nvim" -Name "Neovim"

# 4. WezTerm (Windows-specific)
Link-Directory -Target "$dotfiles\wezterm" -Link "$env:USERPROFILE\.config\wezterm" -Name "WezTerm"

# 5. Oh-My-Posh themes
Link-Directory -Target "$dotfiles\powershell" -Link "$env:USERPROFILE\.config\oh-my-posh" -Name "Oh-My-Posh"

# 6. PowerShell 7 Profile
$psDir = "$env:USERPROFILE\Documents\PowerShell"
if (-not (Test-Path $psDir)) {
    New-Item -ItemType Directory -Path $psDir -Force | Out-Null
}

$psProfileFile = "$psDir\Microsoft.PowerShell_profile.ps1"
$repoProfileFile = "$dotfiles\powershell\Microsoft.PowerShell_profile.ps1"

# Copy helper files to Documents\PowerShell
if (Test-Path "$dotfiles\powershell\powershell.config.json") {
    Copy-Item "$dotfiles\powershell\powershell.config.json" "$psDir\powershell.config.json" -Force
}
if (Test-Path "$dotfiles\powershell\Utils.ps1") {
    Copy-Item "$dotfiles\powershell\Utils.ps1" "$psDir\Utils.ps1" -Force
}

$loaderContent = @"
# ⚡ Dotfiles Profile Loader
# This automatically executes your profile directly from your Git repository:
. "$repoProfileFile"
"@

# Check if profile already loads repo profile
$alreadyLoading = $false
if (Test-Path $psProfileFile) {
    $existingContent = Get-Content $psProfileFile -Raw -ErrorAction SilentlyContinue
    if ($existingContent -and $existingContent -match [regex]::Escape($repoProfileFile)) {
        $alreadyLoading = $true
    } else {
        $profileBackup = "${psProfileFile}.backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
        Write-Host "  Backing up existing PowerShell profile to $profileBackup..." -ForegroundColor Yellow
        Copy-Item $psProfileFile $profileBackup -Force
    }
}

if (-not $alreadyLoading) {
    Set-Content -Path $psProfileFile -Value $loaderContent -Encoding utf8
    Write-Host "  ✓ PowerShell profile loader configured in $psProfileFile" -ForegroundColor Green
} else {
    Write-Host "  ✓ PowerShell profile is already configured to load from repository" -ForegroundColor Green
}

# Optional: Install modules
if ($InstallModules) {
    Write-Host "`n📦 Running PowerShell module installation..." -ForegroundColor Cyan
    & "$dotfiles\powershell\install-modules.ps1"
}

Write-Host "`n🎉 All Windows dotfiles linked successfully! Any edits in your editors are now live in Git immediately." -ForegroundColor Cyan
