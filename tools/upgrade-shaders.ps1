[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [switch]$Force,
    [switch]$Rollback
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

if ($Rollback) {
    Restore-TargetBackup -Target 'shaders'
    return
}

$root = Get-RepoRoot
$shadersDir = Join-Path $root 'portable_config\shaders'

Write-Status INFO 'Checking official bloc97/Anime4K release...'
$release = Get-GitHubLatestRelease -Repo 'bloc97/Anime4K'
$latestTag = $release.tag_name

$manifest = Read-UpgradeManifest
$currentTag = if ($manifest.ContainsKey('shaders')) { $manifest['shaders'] } else { 'unknown' }

if (-not $Force -and $currentTag -eq $latestTag -and (Test-Path $shadersDir)) {
    Write-Status SKIP "Anime4K shaders are already up to date ($currentTag)."
    return
}

Write-Status INFO "Anime4K shaders: current=$currentTag -> latest=$latestTag"
if ($CheckOnly) { return }

$asset = $release.assets | Where-Object { $_.name -match '^Anime4K_.*\.zip$' } | Select-Object -First 1
if (-not $asset) {
    throw "Could not find Anime4K zip asset in release $latestTag."
}

$stage = New-StagingDir -Name 'shaders'
try {
    $archive = Join-Path $stage $asset.name
    $extract = Join-Path $stage 'extracted'
    Write-Status INFO "Downloading $($asset.name) ($latestTag)..."
    Invoke-DownloadFile -Url $asset.browser_download_url -OutFile $archive
    Expand-ArchiveSafe -ArchivePath $archive -Destination $extract

    $glslFiles = Get-ChildItem -Path $extract -Recurse -File -Filter '*.glsl'
    if (-not $glslFiles) {
        throw "No .glsl shader files found inside $($asset.name)."
    }

    if (-not (Test-Path $shadersDir)) {
        New-Item -ItemType Directory -Path $shadersDir -Force | Out-Null
    }
    Backup-TargetFiles -Target 'shaders' -DestinationDir $shadersDir -FileNames ($glslFiles | Select-Object -ExpandProperty Name) -PreviousVersion $currentTag
    foreach ($file in $glslFiles) {
        Copy-Item -Path $file.FullName -Destination (Join-Path $shadersDir $file.Name) -Force
    }

    $manifest['shaders'] = $latestTag
    Save-UpgradeManifest -Manifest $manifest
    Write-Status OK "Installed $($glslFiles.Count) Anime4K shaders ($latestTag) into portable_config/shaders/."
} finally {
    Remove-StagingRoot
}
