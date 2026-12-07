<#
.SYNOPSIS
    Copies the latest live configuration files from your Windows system back into this dotfiles repository.
#>
param()

$dotfiles = $PSScriptRoot

function Sync-Directory {
    param(
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Destination
    )
    if (-not (Test-Path $Source)) { return }
    if (-not (Test-Path $Destination)) {
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    }
    & robocopy $Source $Destination /MIR /XD .git lazy /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy failed syncing $Source -> $Destination (exit code $LASTEXITCODE)"
    }
}

Write-Host "⚡ Syncing live configurations into dotfiles repo..." -ForegroundColor Cyan

# 1. Alacritty
if (Test-Path "$env:APPDATA\alacritty") {
    Copy-Item "$env:APPDATA\alacritty\alacritty.toml" "$dotfiles\alacritty\alacritty.toml" -Force -ErrorAction SilentlyContinue
    Copy-Item "$env:APPDATA\alacritty\theme.toml" "$dotfiles\alacritty\theme.toml" -Force -ErrorAction SilentlyContinue
    Copy-Item "$env:APPDATA\alacritty\themes\*.toml" "$dotfiles\alacritty\themes\" -Force -ErrorAction SilentlyContinue
    Write-Host "✓ Synced Alacritty" -ForegroundColor Green
}

# 2. Herdr
if (Test-Path "$env:APPDATA\herdr\config.toml") {
    Copy-Item "$env:APPDATA\herdr\config.toml" "$dotfiles\herdr\config.toml" -Force
    Write-Host "✓ Synced Herdr" -ForegroundColor Green
}

# 3. Neovim
$nvimSrc = "$env:LOCALAPPDATA\nvim"
if (Test-Path $nvimSrc) {
    foreach ($file in @("init.lua", ".luarc.json", "help.md", "lazy-lock.json", "nvim-pack-lock.json")) {
        if (Test-Path "$nvimSrc\$file") {
            Copy-Item "$nvimSrc\$file" "$dotfiles\nvim\$file" -Force
        }
    }
    Sync-Directory "$nvimSrc\lua" "$dotfiles\nvim\lua"
    Write-Host "✓ Synced Neovim" -ForegroundColor Green
}

# 4. PowerShell 7
$psSrc = "$env:USERPROFILE\Documents\PowerShell"
if (Test-Path $psSrc) {
    Copy-Item "$psSrc\Microsoft.PowerShell_profile.ps1" "$dotfiles\powershell\Microsoft.PowerShell_profile.ps1" -Force -ErrorAction SilentlyContinue
    Copy-Item "$psSrc\powershell.config.json" "$dotfiles\powershell\powershell.config.json" -Force -ErrorAction SilentlyContinue
    Copy-Item "$psSrc\Utils.ps1" "$dotfiles\powershell\Utils.ps1" -Force -ErrorAction SilentlyContinue
    Write-Host "✓ Synced PowerShell" -ForegroundColor Green
}

# 5. WezTerm
$wezSrc = "$env:USERPROFILE\.config\wezterm"
if (Test-Path $wezSrc) {
    Copy-Item "$wezSrc\wezterm.lua" "$dotfiles\wezterm\wezterm.lua" -Force -ErrorAction SilentlyContinue
    Copy-Item "$wezSrc\.stylua.toml" "$dotfiles\wezterm\.stylua.toml" -Force -ErrorAction SilentlyContinue
    Copy-Item "$wezSrc\cog.toml" "$dotfiles\wezterm\cog.toml" -Force -ErrorAction SilentlyContinue
    foreach ($dir in @("config", "events", "mappings", "picker", "utils")) {
        Sync-Directory "$wezSrc\$dir" "$dotfiles\wezterm\$dir"
    }
    Write-Host "✓ Synced WezTerm" -ForegroundColor Green
}

Write-Host "`nGit Status:" -ForegroundColor Yellow
git -C $dotfiles status --short
