[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [switch]$Force,
    [switch]$Rollback
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

if ($Rollback) {
    Restore-TargetBackup -Target 'ytdlp'
    return
}

$root = Get-RepoRoot
$targetExe = Join-Path $root 'yt-dlp.exe'

Write-Status INFO 'Checking official yt-dlp/yt-dlp release...'
$release = Get-GitHubLatestRelease -Repo 'yt-dlp/yt-dlp'
$latestTag = $release.tag_name

$currentVersion = if (Test-Path $targetExe) {
    (& $targetExe --version 2>$null | Select-Object -First 1).Trim()
} else {
    'not installed'
}

if (-not $Force -and $currentVersion -eq $latestTag) {
    Write-Status SKIP "yt-dlp is already up to date ($currentVersion)."
    return
}

Write-Status INFO "yt-dlp: current=$currentVersion -> latest=$latestTag"
if ($CheckOnly) { return }

$exeAsset = $release.assets | Where-Object { $_.name -eq 'yt-dlp.exe' } | Select-Object -First 1
$sumAsset = $release.assets | Where-Object { $_.name -eq 'SHA2-256SUMS' } | Select-Object -First 1
if (-not $exeAsset) {
    throw "Could not find 'yt-dlp.exe' in release $latestTag."
}

$stage = New-StagingDir -Name 'ytdlp'
try {
    $tmpExe = Join-Path $stage 'yt-dlp.exe'
    Write-Status INFO "Downloading yt-dlp.exe ($latestTag)..."
    Invoke-DownloadFile -Url $exeAsset.browser_download_url -OutFile $tmpExe

    if ($sumAsset) {
        $tmpSums = Join-Path $stage 'SHA2-256SUMS'
        Invoke-DownloadFile -Url $sumAsset.browser_download_url -OutFile $tmpSums
        $line = Get-Content -Path $tmpSums | Where-Object { $_ -match '\syt-dlp\.exe$' } | Select-Object -First 1
        if ($line) {
            $expectedHash = ($line -split '\s+')[0]
            Assert-FileSha256 -FilePath $tmpExe -ExpectedHash $expectedHash
            Write-Status INFO 'SHA-256 verified.'
        }
    }

    Backup-TargetFiles -Target 'ytdlp' -DestinationDir $root -FileNames @('yt-dlp.exe') -PreviousVersion $currentVersion
    Move-Item -Path $tmpExe -Destination $targetExe -Force
    $manifest = Read-UpgradeManifest
    $manifest['ytdlp'] = $latestTag
    Save-UpgradeManifest -Manifest $manifest
    Write-Status OK "yt-dlp upgraded to $latestTag."
} finally {
    Remove-StagingRoot
}
