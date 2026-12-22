[CmdletBinding()]
param(
    [ValidateSet('x86_64-v3', 'x86_64')][string]$Variant = 'x86_64-v3',
    [switch]$CheckOnly,
    [switch]$Force,
    [switch]$Rollback
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

if ($Rollback) {
    Restore-TargetBackup -Target 'mpv'
    return
}

$root = Get-RepoRoot
$mpvExe = Join-Path $root 'mpv.exe'

Write-Status INFO 'Checking official zhongfly/mpv-winbuild release (mpv.io Windows builds)...'
$release = Get-GitHubLatestRelease -Repo 'zhongfly/mpv-winbuild'
$latestTag = $release.tag_name

$manifest = Read-UpgradeManifest
$currentTag = if ($manifest.ContainsKey('mpv')) {
    $manifest['mpv']
} elseif (Test-Path $mpvExe) {
    ((& (Join-Path $root 'mpv.com') --version 2>$null | Select-Object -First 1) -replace '^mpv\s+', '').Trim()
} else {
    'not installed'
}

if (-not $Force -and $currentTag -eq $latestTag) {
    Write-Status SKIP "mpv is already up to date ($currentTag)."
    return
}

Write-Status INFO "mpv: current=$currentTag -> latest=$latestTag ($Variant)"
if ($CheckOnly) { return }

Assert-NoRunningMpv

$pattern = if ($Variant -eq 'x86_64-v3') {
    '^mpv-x86_64-v3-\d.*\.7z$'
} else {
    '^mpv-x86_64-\d.*\.7z$'
}
$asset = $release.assets | Where-Object { $_.name -match $pattern } | Select-Object -First 1
if (-not $asset) {
    throw "Could not find asset matching '$pattern' in release $latestTag."
}

$stage = New-StagingDir -Name 'mpv'
try {
    $archive = Join-Path $stage $asset.name
    $extract = Join-Path $stage 'extracted'
    Write-Status INFO "Downloading $($asset.name)..."
    Invoke-DownloadFile -Url $asset.browser_download_url -OutFile $archive
    Write-Status INFO "Extracting $($asset.name)..."
    Expand-ArchiveSafe -ArchivePath $archive -Destination $extract

    $extractedMpv = Get-ChildItem -Path $extract -Recurse -File -Filter 'mpv.exe' | Select-Object -First 1
    if (-not $extractedMpv) {
        throw "Extracted archive did not contain mpv.exe."
    }
    $sourceDir = $extractedMpv.DirectoryName

    # Copy only runtime binaries/helper files; never touch portable_config/, yt-dlp.exe, tools/, or git files
    $allowedExtensions = @('.exe', '.com', '.dll', '.bat')
    $runtimeFiles = Get-ChildItem -Path $sourceDir -File | Where-Object {
        $allowedExtensions -contains $_.Extension.ToLowerInvariant() -and $_.Name -ne 'yt-dlp.exe'
    }
    Backup-TargetFiles -Target 'mpv' -DestinationDir $root -FileNames ($runtimeFiles | Select-Object -ExpandProperty Name) -PreviousVersion $currentTag
    foreach ($file in $runtimeFiles) {
        Copy-Item -Path $file.FullName -Destination (Join-Path $root $file.Name) -Force
    }

    $manifest['mpv'] = $latestTag
    Save-UpgradeManifest -Manifest $manifest
    Write-Status OK "mpv upgraded to $latestTag (portable_config preserved)."
} finally {
    Remove-StagingRoot
}
