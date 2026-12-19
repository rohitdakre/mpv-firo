Set-StrictMode -Version Latest

function Get-RepoRoot {
    return (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}

function Get-LogsDir {
    $dir = Join-Path (Get-RepoRoot) 'logs'
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    return $dir
}

function Write-UpgradeLog {
    param(
        [Parameter(Mandatory)][string]$Level,
        [Parameter(Mandatory)][string]$Message
    )
    try {
        $logFile = Join-Path (Get-LogsDir) 'upgrade.log'
        $maxBytes = 2MB
        if ((Test-Path $logFile) -and ((Get-Item $logFile).Length -ge $maxBytes)) {
            $backup = "$logFile.1"
            if (Test-Path $backup) { Remove-Item $backup -Force }
            Move-Item $logFile $backup -Force
        }
        $ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        Add-Content -Path $logFile -Value "[$ts] [$Level] $Message" -Encoding UTF8
    } catch {
        # Never break upgrades if logging itself fails
    }
}

function Write-Status {
    param(
        [Parameter(Mandatory)][ValidateSet('INFO', 'OK', 'SKIP', 'WARN', 'ERR')][string]$Level,
        [Parameter(Mandatory)][string]$Message
    )
    $colors = @{
        INFO = 'Cyan'
        OK   = 'Green'
        SKIP = 'DarkGray'
        WARN = 'Yellow'
        ERR  = 'Red'
    }
    Write-Host "[$Level] $Message" -ForegroundColor $colors[$Level]
    Write-UpgradeLog -Level $Level -Message $Message
}

function Get-GitHubLatestRelease {
    param([Parameter(Mandatory)][string]$Repo)

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $headers = @{
        'User-Agent' = 'mpv-portable-upgrader/1.0'
        'Accept'     = 'application/vnd.github+json'
    }
    $uri = "https://api.github.com/repos/$Repo/releases/latest"
    return Invoke-RestMethod -Uri $uri -Headers $headers -ErrorAction Stop
}

function Invoke-DownloadFile {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$OutFile
    )
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $parent = Split-Path -Parent $OutFile
    if (-not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source -L -sS --fail -A 'mpv-portable-upgrader/1.0' -o $OutFile $Url
        if ($LASTEXITCODE -ne 0) {
            throw "Download failed (curl exit code $LASTEXITCODE) for '$Url'."
        }
        return
    }
    $client = New-Object System.Net.WebClient
    $client.Headers.Add('User-Agent', 'mpv-portable-upgrader/1.0')
    $client.DownloadFile($Url, $OutFile)
}

function Assert-FileSha256 {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter(Mandatory)][string]$ExpectedHash
    )
    $actual = (Get-FileHash -Path $FilePath -Algorithm SHA256).Hash.ToLowerInvariant()
    $expected = $ExpectedHash.Trim().ToLowerInvariant()
    if ($actual -ne $expected) {
        throw "SHA-256 mismatch for '$FilePath'. Expected $expected, got $actual."
    }
}

function Expand-ArchiveSafe {
    param(
        [Parameter(Mandatory)][string]$ArchivePath,
        [Parameter(Mandatory)][string]$Destination
    )
    if (Test-Path $Destination) {
        Remove-Item -Path $Destination -Recurse -Force
    }
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null

    $ext = [System.IO.Path]::GetExtension($ArchivePath).ToLowerInvariant()
    if ($ext -eq '.zip') {
        Expand-Archive -Path $ArchivePath -DestinationPath $Destination -Force
        return
    }

    $sevenZip = Get-Command 7z -ErrorAction SilentlyContinue
    if ($sevenZip) {
        & $sevenZip.Source x $ArchivePath "-o$Destination" -y | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "7z extraction failed with exit code $LASTEXITCODE."
        }
        return
    }

    $tar = Get-Command tar -ErrorAction SilentlyContinue
    if ($tar) {
        & $tar.Source -xf $ArchivePath -C $Destination
        if ($LASTEXITCODE -ne 0) {
            throw "tar extraction failed with exit code $LASTEXITCODE."
        }
        return
    }

    throw "No archive extractor found for '$ArchivePath' (install 7-Zip or Windows bsdtar)."
}

function Assert-NoRunningMpv {
    $procs = Get-Process -Name 'mpv' -ErrorAction SilentlyContinue
    if ($procs) {
        $pids = ($procs | Select-Object -ExpandProperty Id) -join ', '
        throw "mpv.exe is currently running (PID: $pids). Close mpv before upgrading binaries."
    }
}

function Get-ManifestPath {
    return (Join-Path $PSScriptRoot '.versions.json')
}

function Read-UpgradeManifest {
    $path = Get-ManifestPath
    if (-not (Test-Path $path)) { return @{} }
    $raw = Get-Content -Path $path -Raw -ErrorAction SilentlyContinue
    if ([string]::IsNullOrWhiteSpace($raw)) { return @{} }
    $obj = $raw | ConvertFrom-Json
    $map = @{}
    foreach ($prop in $obj.PSObject.Properties) {
        $map[$prop.Name] = $prop.Value
    }
    return $map
}

function Save-UpgradeManifest {
    param([Parameter(Mandatory)][hashtable]$Manifest)
    $path = Get-ManifestPath
    $Manifest | ConvertTo-Json -Depth 4 | Set-Content -Path $path -Encoding UTF8
}

function New-StagingDir {
    param([Parameter(Mandatory)][string]$Name)
    $dir = Join-Path $PSScriptRoot ".tmp\$Name"
    if (Test-Path $dir) {
        Remove-Item -Path $dir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    return $dir
}

function Remove-StagingRoot {
    $tmp = Join-Path $PSScriptRoot '.tmp'
    if (Test-Path $tmp) {
        Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Get-BackupDir {
    param([Parameter(Mandatory)][string]$Target)
    return (Join-Path $PSScriptRoot ".backup\$Target")
}

function Backup-TargetFiles {
    param(
        [Parameter(Mandatory)][string]$Target,
        [Parameter(Mandatory)][string]$DestinationDir,
        [Parameter(Mandatory)][string[]]$FileNames,
        [Parameter(Mandatory)][string]$PreviousVersion
    )
    $backupDir = Get-BackupDir -Target $Target
    $filesDir = Join-Path $backupDir 'files'
    if (Test-Path $backupDir) {
        Remove-Item -Path $backupDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $filesDir -Force | Out-Null

    $addedFiles = @()
    foreach ($name in $FileNames) {
        $src = Join-Path $DestinationDir $name
        if (Test-Path $src) {
            Copy-Item -Path $src -Destination (Join-Path $filesDir $name) -Force
        } else {
            $addedFiles += $name
        }
    }

    $root = Get-RepoRoot
    $relDest = if ($DestinationDir -eq $root) {
        '.'
    } elseif ($DestinationDir.StartsWith($root + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
        $DestinationDir.Substring($root.Length + 1)
    } else {
        $DestinationDir
    }
    $meta = @{
        target          = $Target
        destination     = $relDest
        previousVersion = $PreviousVersion
        addedFiles      = $addedFiles
        timestamp       = (Get-Date).ToString('o')
    }
    $meta | ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $backupDir 'meta.json') -Encoding UTF8
}

function Restore-TargetBackup {
    param([Parameter(Mandatory)][string]$Target)

    $backupDir = Get-BackupDir -Target $Target
    $metaPath = Join-Path $backupDir 'meta.json'
    if (-not (Test-Path $metaPath)) {
        Write-Status WARN "No backup found for '$Target' to roll back."
        return
    }

    if ($Target -eq 'mpv') {
        Assert-NoRunningMpv
    }

    $meta = Get-Content -Path $metaPath -Raw | ConvertFrom-Json
    $root = Get-RepoRoot
    $destDir = if ($meta.destination -eq '.') {
        $root
    } elseif ([System.IO.Path]::IsPathRooted($meta.destination)) {
        $meta.destination
    } else {
        Join-Path $root $meta.destination
    }
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    }

    foreach ($added in ($meta.addedFiles | Where-Object { $_ })) {
        $p = Join-Path $destDir $added
        if (Test-Path $p) {
            Remove-Item -Path $p -Force
        }
    }

    $filesDir = Join-Path $backupDir 'files'
    if (Test-Path $filesDir) {
        foreach ($file in (Get-ChildItem -Path $filesDir -File)) {
            Copy-Item -Path $file.FullName -Destination (Join-Path $destDir $file.Name) -Force
        }
    }

    $manifest = Read-UpgradeManifest
    if ($meta.previousVersion -in @('not installed', 'unknown', '')) {
        $manifest.Remove($Target)
    } else {
        $manifest[$Target] = $meta.previousVersion
    }
    Save-UpgradeManifest -Manifest $manifest
    Write-Status OK "Rolled back $Target to $($meta.previousVersion)."
}
