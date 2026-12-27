param(
    [string]$ConfigPath = "scripts/qa/qa_local.json",

    [string]$ZipPath = "",

    [string]$PrNumber = "",

    [string]$SnapshotName = "",

    [string]$ReportDir = "qa_reports/latest",

    [int]$ToolsTimeoutSeconds = 90,

    [int]$GuestQaTimeoutSeconds = 180
)

$ErrorActionPreference = "Stop"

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

function Invoke-VmRun {
    param(
        [Parameter(Mandatory = $true)][string]$VmRunExe,
        [Parameter(Mandatory = $true)][string[]]$VmArgs,
        [switch]$AllowFailure
    )
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $VmRunExe -T ws @VmArgs 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if (-not $AllowFailure -and $code -ne 0) {
        $text = ($output | Out-String).Trim()
        throw "vmrun failed (exit=$code) args=$($VmArgs[0]): $text"
    }
    return [pscustomobject]@{
        ExitCode = $code
        Output   = ($output | Out-String).Trim()
    }
}

function Invoke-GhCapture {
    param(
        [Parameter(Mandatory = $true)][string[]]$GhArgs
    )
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & gh @GhArgs 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
    }
    return [pscustomobject]@{
        ExitCode = $code
        Output   = ($output | Out-String).Trim()
    }
}

function Wait-ForGuestReady {
    param(
        [Parameter(Mandatory = $true)][string]$VmRunExe,
        [Parameter(Mandatory = $true)][string]$VmxFile,
        [Parameter(Mandatory = $true)][string]$GuestUser,
        [Parameter(Mandatory = $true)][string]$GuestPass,
        [int]$TimeoutSeconds = 90
    )
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        $toolsRes = Invoke-VmRun -VmRunExe $VmRunExe -VmArgs @("checkToolsState", $VmxFile) -AllowFailure
        if ($toolsRes.ExitCode -eq 0 -and $toolsRes.Output -match "running") {
            return $true
        }
        $probeRes = Invoke-VmRun -VmRunExe $VmRunExe -VmArgs @("-gu", $GuestUser, "-gp", $GuestPass, "fileExistsInGuest", $VmxFile, "C:\Windows\explorer.exe") -AllowFailure
        if ($probeRes.ExitCode -eq 0 -and $probeRes.Output -match "exists") {
            return $true
        }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Test-VmRunning {
    param(
        [Parameter(Mandatory = $true)][string]$VmRunExe,
        [Parameter(Mandatory = $true)][string]$VmxFile
    )
    $res = Invoke-VmRun -VmRunExe $VmRunExe -VmArgs @("list") -AllowFailure
    if ($res.ExitCode -ne 0) {
        return $false
    }
    $normTarget = $VmxFile.ToLowerInvariant().Replace("/", "\")
    $normOut = $res.Output.ToLowerInvariant().Replace("/", "\")
    return $normOut.Contains($normTarget)
}

function Resolve-WindowsZipPath {
    param(
        [string]$ExplicitZip,
        [string]$PrNum,
        [string]$DownloadDir
    )
    if ($ExplicitZip) {
        if (-not (Test-Path -LiteralPath $ExplicitZip)) {
            throw "Specified -ZipPath does not exist: $ExplicitZip"
        }
        return (Resolve-Path -LiteralPath $ExplicitZip).Path
    }

    if (-not (Test-Path -LiteralPath $DownloadDir)) {
        New-Item -ItemType Directory -Path $DownloadDir -Force | Out-Null
    }
    $expectedZip = Join-Path $DownloadDir "jinhua_assistant-windows-x64.zip"
    if (Test-Path -LiteralPath $expectedZip) {
        return $expectedZip
    }

    $ghCmd = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $ghCmd) {
        throw "No -ZipPath supplied and gh CLI is not available to download CI artifact."
    }

    $runId = ""
    if ($PrNum) {
        $checksRes = Invoke-GhCapture -GhArgs @("pr", "checks", $PrNum, "--json", "name,link")
        if ($checksRes.ExitCode -ne 0) {
            throw "Failed to inspect PR #$PrNum checks via gh: $($checksRes.Output)"
        }
        $parsedChecks = $checksRes.Output | ConvertFrom-Json
        $checks = @($parsedChecks)
        foreach ($c in $checks) {
            if ($c.link -match "/actions/runs/(\d+)") {
                $runId = $Matches[1]
                break
            }
        }
    } else {
        $repoRes = Invoke-GhCapture -GhArgs @("repo", "view", "--json", "nameWithOwner", "--jq", ".nameWithOwner")
        if ($repoRes.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($repoRes.Output)) {
            throw "Failed to resolve GitHub repository name via gh. Please pass -PrNumber or -ZipPath explicitly."
        }
        $repoSlug = $repoRes.Output.Trim()

        $runsRes = Invoke-GhCapture -GhArgs @("run", "list", "--workflow", "ci_cd.yml", "--status", "success", "--limit", "20", "--json", "databaseId,event")
        if ($runsRes.ExitCode -ne 0) {
            throw "Failed to list successful ci_cd.yml workflow runs via gh. Please pass -PrNumber or -ZipPath explicitly."
        }
        $parsedRuns = $runsRes.Output | ConvertFrom-Json
        $runs = @($parsedRuns)
        foreach ($r in $runs) {
            $candId = [string]$r.databaseId
            if (-not $candId) {
                continue
            }
            $artRes = Invoke-GhCapture -GhArgs @("api", "repos/$repoSlug/actions/runs/$candId/artifacts")
            if ($artRes.ExitCode -ne 0) {
                continue
            }
            $artObj = $artRes.Output | ConvertFrom-Json
            if ($artObj -and $artObj.artifacts) {
                $artifactsList = @($artObj.artifacts)
                $winArt = @($artifactsList | Where-Object { $_.name -eq "windows-zip" -and -not $_.expired })
                if ($winArt.Count -gt 0) {
                    $runId = $candId
                    break
                }
            }
        }
    }

    if (-not $runId) {
        throw "Could not find a recent successful ci_cd.yml run containing an unexpired 'windows-zip' artifact. Please pass -PrNumber or -ZipPath explicitly."
    }

    Write-Host "Downloading windows-zip artifact from run $runId ..."
    & gh run download $runId --name windows-zip --dir $DownloadDir
    if ($LASTEXITCODE -ne 0) {
        throw "gh run download failed for run $runId"
    }

    if (-not (Test-Path -LiteralPath $expectedZip)) {
        throw "Downloaded artifact does not contain $expectedZip"
    }
    return $expectedZip
}

function Escape-PsSingleQuote {
    param([string]$Value)
    return $Value.Replace("'", "''")
}

$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$guestScriptHostPath = Join-Path $scriptDir "guest_windows_qa.ps1"
if (-not (Test-Path -LiteralPath $guestScriptHostPath)) {
    throw "Missing guest script: $guestScriptHostPath"
}

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    throw "Config file not found: $ConfigPath (copy scripts/qa/qa_local.example.json to scripts/qa/qa_local.json)"
}

$cfg = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$vmCfg = $cfg.vmware

$vmrunPath = [string]$vmCfg.vmrun_path
$vmcliPath = [string]$vmCfg.vmcli_path
$vmxPath = [string]$vmCfg.vmx_path
$effectiveSnapshot = if ($SnapshotName) { $SnapshotName } else { [string]$vmCfg.snapshot_name }
$guestUser = [string]$vmCfg.guest_user
$guestPass = [string]$vmCfg.guest_pass
$sharedHostDir = [string]$vmCfg.shared_host_dir
$sharedGuestUnc = [string]$vmCfg.shared_guest_unc
$autoLogonIfLocked = [bool]$vmCfg.auto_logon_if_locked

foreach ($pair in @(
    @{ Name = "vmrun_path"; Val = $vmrunPath },
    @{ Name = "vmx_path"; Val = $vmxPath },
    @{ Name = "snapshot_name"; Val = $effectiveSnapshot },
    @{ Name = "guest_user"; Val = $guestUser },
    @{ Name = "guest_pass"; Val = $guestPass },
    @{ Name = "shared_host_dir"; Val = $sharedHostDir },
    @{ Name = "shared_guest_unc"; Val = $sharedGuestUnc }
)) {
    if ([string]::IsNullOrWhiteSpace($pair.Val) -or $pair.Val.StartsWith("<")) {
        throw "Invalid or unconfigured vmware.$($pair.Name) in $ConfigPath"
    }
}

if (-not (Test-Path -LiteralPath $vmrunPath)) {
    throw "vmrun.exe not found: $vmrunPath"
}
if (-not (Test-Path -LiteralPath $vmxPath)) {
    throw "VMX file not found: $vmxPath"
}

$winReportDir = Join-Path $ReportDir "windows"
$downloadDir = Join-Path $ReportDir "downloads"
if (-not (Test-Path -LiteralPath $winReportDir)) {
    New-Item -ItemType Directory -Path $winReportDir -Force | Out-Null
}
$resultHostPath = Join-Path $winReportDir "windows_result.json"
$screenshotHostPath = Join-Path $winReportDir "app_screen.png"
$tempHelperDir = Join-Path $winReportDir "helpers"
if (-not (Test-Path -LiteralPath $tempHelperDir)) {
    New-Item -ItemType Directory -Path $tempHelperDir -Force | Out-Null
}

$resolvedZip = Resolve-WindowsZipPath -ExplicitZip $ZipPath -PrNum $PrNumber -DownloadDir $downloadDir
$runId = (Get-Date).ToString("yyyyMMdd_HHmmss") + "_" + ([Guid]::NewGuid().ToString("N").Substring(0, 6))
$sharedRunHostDir = Join-Path $sharedHostDir "jinhua_qa_$runId"
$sharedRunGuestDir = "$sharedGuestUnc\jinhua_qa_$runId"
$vmStartedByUs = $false
$screenshotCaptured = $false
$finalExitCode = 1

try {
    # Step 1: Stop VM if running, then revert cleanly to baseline snapshot.
    if (Test-VmRunning -VmRunExe $vmrunPath -VmxFile $vmxPath) {
        Write-Host "Stopping running VM before reverting snapshot..."
        $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("stop", $vmxPath, "soft") -AllowFailure
        Start-Sleep -Seconds 3
    }

    Write-Host "Reverting VM to snapshot '$effectiveSnapshot' ..."
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("revertToSnapshot", $vmxPath, $effectiveSnapshot)

    # Step 2: Start VM headless and wait for VMware Tools.
    Write-Host "Starting VM (nogui) ..."
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("start", $vmxPath, "nogui")
    $vmStartedByUs = $true

    if (-not (Wait-ForGuestReady -VmRunExe $vmrunPath -VmxFile $vmxPath -GuestUser $guestUser -GuestPass $guestPass -TimeoutSeconds $ToolsTimeoutSeconds)) {
        throw "Timed out waiting for guest VMware Tools / fileExistsInGuest readiness (${ToolsTimeoutSeconds}s)."
    }

    # Ensure guest staging directory exists.
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "createDirectoryInGuest", $vmxPath, "C:\vm-setup") -AllowFailure

    # Step 3: Unattended desktop session guard (volatile runtime only; never updates snapshot).
    $checkExplorerHost = Join-Path $tempHelperDir "check_explorer.ps1"
    $checkExplorerContent = @'
$p = Get-Process -Name explorer -ErrorAction SilentlyContinue
$enc = New-Object System.Text.UTF8Encoding($false)
$state = if ($p) { "LOGGED_IN" } else { "LOCKED" }
[System.IO.File]::WriteAllText("C:\vm-setup\session_state.txt", $state, $enc)
'@
    Write-Utf8NoBom -Path $checkExplorerHost -Text $checkExplorerContent
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $checkExplorerHost, "C:\vm-setup\check_explorer.ps1")
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "runProgramInGuest", $vmxPath, "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\vm-setup\check_explorer.ps1") -AllowFailure

    $sessionStateHost = Join-Path $tempHelperDir "session_state.txt"
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromGuestToHost", $vmxPath, "C:\vm-setup\session_state.txt", $sessionStateHost) -AllowFailure
    $sessionState = if (Test-Path -LiteralPath $sessionStateHost) { (Get-Content -LiteralPath $sessionStateHost -Raw -Encoding UTF8).Trim() } else { "LOCKED" }

    if ($sessionState -ne "LOGGED_IN" -and $autoLogonIfLocked) {
        Write-Host "Guest desktop locked; injecting volatile one-shot AutoAdminLogon and restarting guest..."
        $escUser = Escape-PsSingleQuote $guestUser
        $escPass = Escape-PsSingleQuote $guestPass
        $autoLogonHost = Join-Path $tempHelperDir "volatile_autologon.ps1"
        $autoLogonContent = @"
`$winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
New-ItemProperty -Path `$winlogon -Name 'AutoAdminLogon' -Value '1' -PropertyType String -Force | Out-Null
New-ItemProperty -Path `$winlogon -Name 'AutoLogonCount' -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path `$winlogon -Name 'DefaultUserName' -Value '$escUser' -PropertyType String -Force | Out-Null
New-ItemProperty -Path `$winlogon -Name 'DefaultPassword' -Value '$escPass' -PropertyType String -Force | Out-Null
Restart-Computer -Force
"@
        Write-Utf8NoBom -Path $autoLogonHost -Text $autoLogonContent
        $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $autoLogonHost, "C:\vm-setup\volatile_autologon.ps1")
        $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "runProgramInGuest", $vmxPath, "-noWait", "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\vm-setup\volatile_autologon.ps1") -AllowFailure

        Start-Sleep -Seconds 6
        if (-not (Wait-ForGuestReady -VmRunExe $vmrunPath -VmxFile $vmxPath -GuestUser $guestUser -GuestPass $guestPass -TimeoutSeconds $ToolsTimeoutSeconds)) {
            throw "Timed out waiting for guest readiness after volatile AutoLogon reboot."
        }

        $explorerReady = $false
        $expSw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($expSw.Elapsed.TotalSeconds -lt 45) {
            Remove-Item -LiteralPath $sessionStateHost -Force -ErrorAction SilentlyContinue
            $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "runProgramInGuest", $vmxPath, "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\vm-setup\check_explorer.ps1") -AllowFailure
            $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromGuestToHost", $vmxPath, "C:\vm-setup\session_state.txt", $sessionStateHost) -AllowFailure
            if (Test-Path -LiteralPath $sessionStateHost) {
                $cur = (Get-Content -LiteralPath $sessionStateHost -Raw -Encoding UTF8).Trim()
                if ($cur -eq "LOGGED_IN") {
                    $explorerReady = $true
                    break
                }
            }
            Start-Sleep -Seconds 2
        }
        if (-not $explorerReady) {
            throw "Guest explorer.exe did not start after volatile AutoLogon reboot."
        }
    }

    # Step 4: Stage zip in shared directory and copy guest QA script.
    New-Item -ItemType Directory -Path $sharedRunHostDir -Force | Out-Null
    $sharedZipHost = Join-Path $sharedRunHostDir "jinhua_assistant-windows-x64.zip"
    Copy-Item -LiteralPath $resolvedZip -Destination $sharedZipHost -Force

    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $guestScriptHostPath, "C:\vm-setup\guest_windows_qa.ps1")

    $guestZipSource = "$sharedRunGuestDir\jinhua_assistant-windows-x64.zip"
    $guestResultPath = "C:\vm-setup\windows_result.json"
    $guestReadyPath = "C:\vm-setup\ready.flag"
    $guestLauncherHost = Join-Path $tempHelperDir "run_guest_qa.ps1"
    $guestLauncherContent = @"
& 'C:\vm-setup\guest_windows_qa.ps1' ``
  -ZipSourcePath '$(Escape-PsSingleQuote $guestZipSource)' ``
  -ReportOutPath '$guestResultPath' ``
  -ReadySignalPath '$guestReadyPath' ``
  -WorkDir 'C:\vm-test\jinhua' ``
  -KeepAliveSeconds 10
"@
    Write-Utf8NoBom -Path $guestLauncherHost -Text $guestLauncherContent
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $guestLauncherHost, "C:\vm-setup\run_guest_qa.ps1")

    # Step 5: Execute guest QA script in interactive desktop session (with retries for vmusr startup).
    Write-Host "Running guest_windows_qa.ps1 in interactive guest session..."
    $interactiveArgs = @(
        "-gu", $guestUser,
        "-gp", $guestPass,
        "runProgramInGuest",
        $vmxPath,
        "-noWait",
        "-interactive",
        "-activeWindow",
        "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe",
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        "C:\vm-setup\run_guest_qa.ps1"
    )
    $maxLaunchAttempts = 8
    $launched = $false
    $lastLaunchOutput = ""
    for ($attempt = 1; $attempt -le $maxLaunchAttempts; $attempt++) {
        $launchRes = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs $interactiveArgs -AllowFailure
        if ($launchRes.ExitCode -eq 0) {
            Write-Host "Interactive guest launch succeeded on attempt $attempt/$maxLaunchAttempts."
            $launched = $true
            break
        }
        $lastLaunchOutput = $launchRes.Output
        Write-Host "Interactive guest launch attempt $attempt/$maxLaunchAttempts failed (exit=$($launchRes.ExitCode)): $lastLaunchOutput"
        if ($attempt -lt $maxLaunchAttempts) {
            Start-Sleep -Seconds 4
        }
    }
    if (-not $launched) {
        throw "Failed to launch guest_windows_qa.ps1 interactively after $maxLaunchAttempts attempts: $lastLaunchOutput"
    }

    $readyFlagHost = Join-Path $tempHelperDir "ready.flag"
    $qaSw = [System.Diagnostics.Stopwatch]::StartNew()
    $resultCopied = $false

    while ($qaSw.Elapsed.TotalSeconds -lt $GuestQaTimeoutSeconds) {
        if (-not $screenshotCaptured) {
            $readyCheck = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "fileExistsInGuest", $vmxPath, $guestReadyPath) -AllowFailure
            if ($readyCheck.ExitCode -eq 0 -and $readyCheck.Output -match "exists") {
                $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromGuestToHost", $vmxPath, $guestReadyPath, $readyFlagHost) -AllowFailure
                if ($vmcliPath -and (Test-Path -LiteralPath $vmcliPath)) {
                    Write-Host "Capturing guest screenshot via vmcli MKS..."
                    $absShot = [System.IO.Path]::GetFullPath($screenshotHostPath)
                    & $vmcliPath $vmxPath MKS captureScreenshot $absShot 2>&1 | Out-Null
                    if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $absShot)) {
                        $screenshotCaptured = $true
                    }
                } else {
                    $screenshotCaptured = $true
                }
            }
        }

        $resCheck = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "fileExistsInGuest", $vmxPath, $guestResultPath) -AllowFailure
        if ($resCheck.ExitCode -eq 0 -and $resCheck.Output -match "exists") {
            $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromGuestToHost", $vmxPath, $guestResultPath, $resultHostPath)
            $resultCopied = $true
            break
        }

        Start-Sleep -Seconds 2
    }

    if (-not $resultCopied) {
        throw "Timed out waiting for guest windows_result.json (${GuestQaTimeoutSeconds}s)."
    }

    $guestResult = Get-Content -LiteralPath $resultHostPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($guestResult.status -eq "PASS") {
        $finalExitCode = 0
    } else {
        $finalExitCode = 1
    }
} catch {
    $errMsg = $_.Exception.Message
    Write-Error "VMware QA failed: $errMsg" -ErrorAction Continue
    $fallback = [ordered]@{
        status     = "FAIL"
        snapshot   = $effectiveSnapshot
        errors     = @($errMsg)
        screenshot = if (Test-Path -LiteralPath $screenshotHostPath) { $screenshotHostPath } else { "" }
    } | ConvertTo-Json -Depth 4
    Write-Utf8NoBom -Path $resultHostPath -Text $fallback
    $finalExitCode = 1
} finally {
    # Step 6: Always shut down VM to release host 4 GB RAM and remove temporary shared subdir.
    if ($vmStartedByUs -or (Test-VmRunning -VmRunExe $vmrunPath -VmxFile $vmxPath)) {
        Write-Host "Shutting down VM cleanly (soft) ..."
        $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("stop", $vmxPath, "soft") -AllowFailure
    }

    if ($sharedRunHostDir -and (Test-Path -LiteralPath $sharedRunHostDir)) {
        Write-Host "Cleaning temporary shared directory: $sharedRunHostDir"
        Remove-Item -LiteralPath $sharedRunHostDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    if (Test-Path -LiteralPath $tempHelperDir) {
        Remove-Item -LiteralPath $tempHelperDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

exit $finalExitCode
