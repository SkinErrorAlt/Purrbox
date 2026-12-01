$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Owner = 'SkinErrorAlt'
$Repo = 'Purrbox'
$Branch = 'main'
$GodotVersion = '4.7.2-stable'
$Agent = @{ 'User-Agent' = 'Purrbox-Updater' }

$Root = Split-Path -Parent $PSScriptRoot
$Tools = Join-Path $Root 'Tools'
$VersionFile = Join-Path $Tools 'version.txt'
$PathFile = Join-Path $Tools 'godot_path.txt'

function Say($text) { Write-Host $text }

function Stop-Here($text) {
    Say ''
    Say $text
    Say ''
    Read-Host 'Press Enter to close'
    exit 1
}

if (-not (Test-Path (Join-Path $Root 'project.godot'))) {
    Stop-Here 'Update.bat has to sit in the Purrbox folder, next to project.godot.'
}

Say 'Purrbox'
Say ''
Say 'Checking for updates...'

$latest = $null
try {
    $latest = (Invoke-RestMethod "https://api.github.com/repos/$Owner/$Repo/commits/$Branch" -Headers $Agent).sha
} catch {
    Say 'Could not reach GitHub, so this opens the version you already have.'
}

$isClone = Test-Path (Join-Path $Root '.git')
$updated = $false
if ($latest) {
    if ($isClone) {
        $git = Get-Command git -ErrorAction SilentlyContinue
        $branch = if ($git) { (& git -C $Root rev-parse --abbrev-ref HEAD).Trim() } else { '' }
        if ($branch -ne $Branch) {
            Say 'This is a working copy, not a downloaded one, so it is left exactly as it is.'
        } else {
            & git -C $Root pull --ff-only origin $Branch
            if ($LASTEXITCODE -ne 0) { Say 'The update could not be applied. Opening the version you have.' } else { $updated = $true }
        }
    } else {
        $have = if (Test-Path $VersionFile) { (Get-Content $VersionFile -Raw).Trim() } else { '' }
        if ($have -eq $latest) {
            Say 'Up to date.'
        } else {
            Say 'Downloading the latest Purrbox...'
            $zip = Join-Path $env:TEMP "purrbox-$latest.zip"
            $unpack = Join-Path $env:TEMP "purrbox-$latest"
            try {
                Invoke-WebRequest "https://github.com/$Owner/$Repo/archive/$latest.zip" -OutFile $zip -UseBasicParsing -Headers $Agent
                if (Test-Path $unpack) { Remove-Item $unpack -Recurse -Force }
                Expand-Archive $zip $unpack -Force
                $source = Get-ChildItem $unpack -Directory | Select-Object -First 1
                if (-not $source -or -not (Test-Path (Join-Path $source.FullName 'project.godot'))) {
                    throw 'The download was not a Purrbox.'
                }
                robocopy $source.FullName $Root /MIR /R:2 /W:1 /NFL /NDL /NJH /NJS /NP `
                    /XD '.godot' 'Engine' '.git' `
                    /XF 'godot_path.txt' 'screen.txt' 'version.txt' | Out-Null
                if ($LASTEXITCODE -ge 8) { throw 'Copying the new files failed.' }
                Set-Content -Path $VersionFile -Value $latest -Encoding ASCII
                $updated = $true
                Say 'Updated.'
            } catch {
                Say "The update did not finish: $($_.Exception.Message) Opening the version you have."
            } finally {
                if (Test-Path $zip) { Remove-Item $zip -Force }
                if (Test-Path $unpack) { Remove-Item $unpack -Recurse -Force }
            }
        }
    }
}

$godot = $null
if (Test-Path $PathFile) {
    $candidate = (Get-Content $PathFile -Raw).Trim()
    if ($candidate -and (Test-Path $candidate)) { $godot = $candidate }
}
if (-not $godot) {
    $engine = Join-Path $Root 'Engine'
    $godot = Join-Path $engine "Godot_v$($GodotVersion)_win64.exe"
    if (-not (Test-Path $godot)) {
        Say 'Getting Godot, the engine Purrbox runs on. This happens once...'
        New-Item -ItemType Directory -Force $engine | Out-Null
        $gzip = Join-Path $env:TEMP "godot-$GodotVersion.zip"
        try {
            Invoke-WebRequest "https://github.com/godotengine/godot/releases/download/$GodotVersion/Godot_v$($GodotVersion)_win64.exe.zip" -OutFile $gzip -UseBasicParsing -Headers $Agent
            Expand-Archive $gzip $engine -Force
        } catch {
            Stop-Here "Godot could not be downloaded: $($_.Exception.Message)"
        } finally {
            if (Test-Path $gzip) { Remove-Item $gzip -Force }
        }
        if (-not (Test-Path $godot)) { Stop-Here 'Godot downloaded but was not where it should be.' }
    }
    Set-Content -Path $PathFile -Value $godot -Encoding ASCII
}

$console = $godot -replace '\.exe$', '_console.exe'
if (-not (Test-Path $console)) { $console = $godot }
if ($updated -or -not (Test-Path (Join-Path $Root '.godot\extension_list.cfg'))) {
    Say 'Preparing Purrbox for its first run...'
    & $console --path $Root --headless --import 2>&1 | Out-Null
    if (-not (Test-Path (Join-Path $Root '.godot\extension_list.cfg'))) {
        & $console --path $Root --headless --import 2>&1 | Out-Null
    }
}

Say 'Opening Purrbox.'
Start-Process -FilePath $godot -ArgumentList '--path', "`"$Root`"" -WorkingDirectory $Root
