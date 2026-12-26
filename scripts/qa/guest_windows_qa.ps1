param(
    [Parameter(Mandatory = $true)]
    [string]$ZipSourcePath,

    [Parameter(Mandatory = $true)]
    [string]$ReportOutPath,

    [string]$ReadySignalPath = "",

    [string]$WorkDir = "C:\vm-test\jinhua",

    [int]$KeepAliveSeconds = 10,

    [int]$ColdStartTimeoutSeconds = 20
)

$ErrorActionPreference = "Stop"

# Build window title "JinHua ZhuShou" strictly with ASCII char codes for PS 5.1 safety.
$ExpectedTitle = "$([char]0x91D1)$([char]0x82B1)$([char]0x52A9)$([char]0x624B)"
$ExpectedExeName = "jinhua_assistant.exe"
$ForbiddenExeName = "xaut_app.exe"
$LocalZipPath = "C:\vm-test\pkg.zip"
$TestStartTime = Get-Date

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Text
    )
    $parent = Split-Path -Path $Path -Parent
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Text, $enc)
}

function Get-WebView2Version {
    $clientId = "{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
    $regPaths = @(
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\$clientId",
        "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\$clientId",
        "HKCU:\Software\Microsoft\EdgeUpdate\Clients\$clientId"
    )
    foreach ($regPath in $regPaths) {
        if (Test-Path -LiteralPath $regPath) {
            try {
                $pv = (Get-ItemProperty -LiteralPath $regPath -Name "pv" -ErrorAction Stop).pv
                if ($pv) {
                    return [string]$pv
                }
            } catch {
                # Ignore unreadable key and continue checking fallback locations.
            }
        }
    }
    return "NOT_FOUND"
}

function Stop-JinhuaProcesses {
    $procs = Get-Process -Name "jinhua_assistant" -ErrorAction SilentlyContinue
    foreach ($p in $procs) {
        try {
            if ($p.MainWindowHandle -ne [IntPtr]::Zero) {
                $null = $p.CloseMainWindow()
                $null = $p.WaitForExit(3000)
            }
        } catch {
            # Ignore close window failure and fall back to force stop.
        }
        try {
            if (-not $p.HasExited) {
                Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
            }
        } catch {
            # Ignore already exited process.
        }
    }
}

$result = [ordered]@{
    status                = "FAIL"
    started_at            = $TestStartTime.ToString("o")
    finished_at           = ""
    zip_source_path       = $ZipSourcePath
    work_dir              = $WorkDir
    expected_title_found  = $false
    exe_exists            = $false
    forbidden_exe_absent  = $false
    flutter_assets_exists = $false
    vcruntime_exists      = $false
    msvcp_exists          = $false
    webview2_version      = "UNKNOWN"
    vcruntime_version     = "UNKNOWN"
    cold_start_ms         = -1
    single_instance_ok    = $false
    second_exit_code      = -1
    alive_process_count   = 0
    crash_events          = @()
    crash_event_count     = 0
    errors                = @()
}

$mainProc = $null

try {
    # Ensure no stale instance interferes with cold start or mutex tests.
    Stop-JinhuaProcesses

    if (-not (Test-Path -LiteralPath $ZipSourcePath)) {
        throw "ZipSourcePath does not exist: $ZipSourcePath"
    }

    $localZipDir = Split-Path -Path $LocalZipPath -Parent
    if (-not (Test-Path -LiteralPath $localZipDir)) {
        New-Item -ItemType Directory -Path $localZipDir -Force | Out-Null
    }

    Copy-Item -LiteralPath $ZipSourcePath -Destination $LocalZipPath -Force

    if (Test-Path -LiteralPath $WorkDir) {
        Remove-Item -LiteralPath $WorkDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null

    Expand-Archive -LiteralPath $LocalZipPath -DestinationPath $WorkDir -Force

    # Step 2: Artifact compliance verification.
    $exePath = Join-Path $WorkDir $ExpectedExeName
    $forbiddenPath = Join-Path $WorkDir $ForbiddenExeName
    $assetsPath = Join-Path $WorkDir "data\flutter_assets"
    $vcruntimePath = Join-Path $WorkDir "vcruntime140.dll"
    $msvcpPath = Join-Path $WorkDir "msvcp140.dll"

    $result.exe_exists = Test-Path -LiteralPath $exePath
    $result.forbidden_exe_absent = -not (Test-Path -LiteralPath $forbiddenPath)
    $result.flutter_assets_exists = Test-Path -LiteralPath $assetsPath
    $result.vcruntime_exists = Test-Path -LiteralPath $vcruntimePath
    $result.msvcp_exists = Test-Path -LiteralPath $msvcpPath

    if (-not $result.exe_exists) {
        $result.errors += "Missing required executable: $ExpectedExeName"
    }
    if (-not $result.forbidden_exe_absent) {
        $result.errors += "Forbidden legacy executable found: $ForbiddenExeName"
    }
    if (-not $result.flutter_assets_exists) {
        $result.errors += "Missing data\flutter_assets directory"
    }
    if (-not $result.vcruntime_exists) {
        $result.errors += "Missing bundled vcruntime140.dll"
    }
    if (-not $result.msvcp_exists) {
        $result.errors += "Missing bundled msvcp140.dll"
    }

    # Step 3: Record runtime versions.
    $result.webview2_version = Get-WebView2Version
    if ($result.vcruntime_exists) {
        try {
            $vcInfo = (Get-Item -LiteralPath $vcruntimePath).VersionInfo
            if ($vcInfo.FileVersion) {
                $result.vcruntime_version = [string]$vcInfo.FileVersion
            } elseif ($vcInfo.ProductVersion) {
                $result.vcruntime_version = [string]$vcInfo.ProductVersion
            }
        } catch {
            $result.vcruntime_version = "READ_ERROR"
        }
    }

    if ($result.errors.Count -gt 0) {
        throw "Artifact compliance check failed."
    }

    # Step 4: Cold start timing until main window appears with expected title.
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $mainProc = Start-Process -FilePath $exePath -WorkingDirectory $WorkDir -PassThru
    $windowFound = $false
    $timeoutMs = $ColdStartTimeoutSeconds * 1000

    while ($sw.ElapsedMilliseconds -lt $timeoutMs) {
        Start-Sleep -Milliseconds 150
        if ($mainProc.HasExited) {
            $sw.Stop()
            $result.errors += "Primary process exited prematurely with code $($mainProc.ExitCode)"
            break
        }
        $candidates = Get-Process -Name "jinhua_assistant" -ErrorAction SilentlyContinue
        foreach ($cand in $candidates) {
            try {
                $cand.Refresh()
                $title = [string]$cand.MainWindowTitle
                if ($cand.MainWindowHandle -ne [IntPtr]::Zero -and $title -like "*$ExpectedTitle*") {
                    $sw.Stop()
                    $result.cold_start_ms = [int]$sw.ElapsedMilliseconds
                    $result.expected_title_found = $true
                    $mainProc = $cand
                    $windowFound = $true
                    break
                }
            } catch {
                # Process handle may be refreshing.
            }
        }
        if ($windowFound) {
            break
        }
    }

    if (-not $windowFound) {
        $sw.Stop()
        if ($result.errors.Count -eq 0) {
            $result.errors += "Timed out waiting for main window title within ${ColdStartTimeoutSeconds}s"
        }
        throw "Cold start check failed."
    }

    # Step 5: Single-instance mutex check.
    $secondProc = Start-Process -FilePath $exePath -WorkingDirectory $WorkDir -PassThru
    $secondExited = $secondProc.WaitForExit(5000)
    if ($secondExited) {
        $result.second_exit_code = [int]$secondProc.ExitCode
    } else {
        try {
            Stop-Process -Id $secondProc.Id -Force -ErrorAction SilentlyContinue
        } catch {
            # Ignore cleanup error.
        }
        $result.errors += "Second instance did not exit within 5 seconds"
    }

    Start-Sleep -Milliseconds 500
    $aliveProcs = @(Get-Process -Name "jinhua_assistant" -ErrorAction SilentlyContinue)
    $result.alive_process_count = $aliveProcs.Count
    $result.single_instance_ok = ($secondExited -and $result.second_exit_code -eq 0 -and $aliveProcs.Count -eq 1)

    if (-not $result.single_instance_ok) {
        $result.errors += "Single-instance check failed (exited=$secondExited, exitCode=$($result.second_exit_code), aliveCount=$($aliveProcs.Count))"
    }

    # Step 6: Signal host for MKS screenshot and keep alive for stability/crash check.
    if ($ReadySignalPath) {
        Write-Utf8NoBom -Path $ReadySignalPath -Text ("READY " + (Get-Date).ToString("o"))
    }

    if ($KeepAliveSeconds -gt 0) {
        Start-Sleep -Seconds $KeepAliveSeconds
    }

    # Check Windows Application Event Log for crashes mentioning jinhua_assistant.exe.
    try {
        $events = Get-WinEvent -FilterHashtable @{
            LogName   = "Application"
            StartTime = $TestStartTime.AddSeconds(-2)
        } -ErrorAction SilentlyContinue

        if ($events) {
            foreach ($ev in $events) {
                $provider = [string]$ev.ProviderName
                $msg = [string]$ev.Message
                if (($provider -eq "Application Error" -or $provider -eq ".NET Runtime") -and $msg -like "*$ExpectedExeName*") {
                    $result.crash_events += [ordered]@{
                        time_created = $ev.TimeCreated.ToString("o")
                        provider     = $provider
                        event_id     = $ev.Id
                        message      = if ($msg.Length -gt 400) { $msg.Substring(0, 400) } else { $msg }
                    }
                }
            }
        }
    } catch {
        # Event log query may return empty/error on minimal systems; record non-fatal note.
        $result.errors += "Event log query warning: $($_.Exception.Message)"
    }

    $result.crash_event_count = $result.crash_events.Count
    if ($result.crash_event_count -gt 0) {
        $result.errors += "Detected $($result.crash_event_count) crash event(s) for $ExpectedExeName"
    }

    if ($result.errors.Count -eq 0 -and $result.expected_title_found -and $result.single_instance_ok) {
        $result.status = "PASS"
    }
} catch {
    $msg = $_.Exception.Message
    if (-not ($result.errors -contains $msg)) {
        $result.errors += $msg
    }
    $result.status = "FAIL"
} finally {
    Stop-JinhuaProcesses
    $result.finished_at = (Get-Date).ToString("o")
    $jsonText = $result | ConvertTo-Json -Depth 5
    Write-Utf8NoBom -Path $ReportOutPath -Text $jsonText
}

if ($result.status -eq "PASS") {
    exit 0
} else {
    exit 1
}
