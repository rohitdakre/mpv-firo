<#
.SYNOPSIS
    Upgrades portable mpv, yt-dlp, and Anime4K shaders from official GitHub releases
    without touching your portable_config/ settings.

.EXAMPLE
    .\upgrade.ps1 -CheckOnly
    .\upgrade.ps1
    .\upgrade.ps1 -Target ytdlp
    .\upgrade.ps1 -Target mpv -Variant x86_64-v3 -Force
    .\upgrade.ps1 -Rollback
    .\upgrade.ps1 -Target mpv -Rollback
#>
[CmdletBinding()]
param(
    [ValidateSet('all', 'mpv', 'ytdlp', 'shaders')][string]$Target = 'all',
    [ValidateSet('x86_64-v3', 'x86_64')][string]$Variant = 'x86_64-v3',
    [switch]$CheckOnly,
    [switch]$Force,
    [switch]$Rollback
)

$ErrorActionPreference = 'Stop'
$toolsDir = Join-Path $PSScriptRoot 'tools'
. (Join-Path $toolsDir 'common.ps1')

$commonArgs = @{}
if ($Rollback) {
    $commonArgs['Rollback'] = $true
} else {
    if ($CheckOnly) { $commonArgs['CheckOnly'] = $true }
    if ($Force) { $commonArgs['Force'] = $true }
}

Write-UpgradeLog -Level 'INFO' -Message ("--- upgrade.ps1 started (Target=$Target, Variant=$Variant, CheckOnly=$CheckOnly, Force=$Force, Rollback=$Rollback) ---")
try {
    if ($Target -in @('all', 'mpv')) {
        & (Join-Path $toolsDir 'upgrade-mpv.ps1') -Variant $Variant @commonArgs
    }
    if ($Target -in @('all', 'ytdlp')) {
        & (Join-Path $toolsDir 'upgrade-ytdlp.ps1') @commonArgs
    }
    if ($Target -in @('all', 'shaders')) {
        & (Join-Path $toolsDir 'upgrade-shaders.ps1') @commonArgs
    }
    Write-UpgradeLog -Level 'INFO' -Message '--- upgrade.ps1 finished ---'
} catch {
    Write-Status ERR $_.Exception.Message
    if ($_.ScriptStackTrace) {
        Write-UpgradeLog -Level 'ERR' -Message ($_.ScriptStackTrace -replace "`r?`n", ' | ')
    }
    throw
}
