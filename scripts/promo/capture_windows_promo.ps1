param(
    [string]$ConfigPath = "scripts/qa/qa_local.json",

    [string]$ZipPath = "",

    [string]$ReleaseTag = "v3.1.0",

    [string]$PrNumber = "",

    [string]$SnapshotName = "",

    [string]$OutDir = "qa_reports/promo_out/raw",

    [int]$ToolsTimeoutSeconds = 90,

    [int]$GuestTimeoutSeconds = 180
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

function Escape-PsSingleQuote {
    param([string]$Value)
    return $Value.Replace("'", "''")
}

function Save-CroppedWindowScreenshot {
    param(
        [Parameter(Mandatory = $true)][string]$SourcePath,
        [Parameter(Mandatory = $true)][string]$DestinationPath,
        $WindowLeft,
        $WindowTop,
        $WindowWidth,
        $WindowHeight
    )
    Add-Type -AssemblyName System.Drawing
    $cropResult = $null
    $srcBmp = [System.Drawing.Bitmap]::FromFile($SourcePath)
    try {
        $imgW = [int]$srcBmp.Width
        $imgH = [int]$srcBmp.Height

        $hasValidNums = (
            $null -ne $WindowLeft -and
            $null -ne $WindowTop -and
            $null -ne $WindowWidth -and
            $null -ne $WindowHeight
        )
        if ($hasValidNums) {
            $rawLeft = [int]$WindowLeft
            $rawTop = [int]$WindowTop
            $rawWidth = [int]$WindowWidth
            $rawHeight = [int]$WindowHeight

            if ($rawWidth -gt 0 -and $rawHeight -gt 0) {
                $rawRight = $rawLeft + $rawWidth
                $rawBottom = $rawTop + $rawHeight

                $left = [Math]::Max(0, [Math]::Min($rawLeft, $imgW))
                $top = [Math]::Max(0, [Math]::Min($rawTop, $imgH))
                $right = [Math]::Max(0, [Math]::Min($rawRight, $imgW))
                $bottom = [Math]::Max(0, [Math]::Min($rawBottom, $imgH))

                $cropW = $right - $left
                $cropH = $bottom - $top

                if ($cropW -ge 300 -and $cropH -ge 200) {
                    $cropRect = New-Object System.Drawing.Rectangle($left, $top, $cropW, $cropH)
                    $dstBmp = New-Object System.Drawing.Bitmap($cropW, $cropH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                    try {
                        $gfx = [System.Drawing.Graphics]::FromImage($dstBmp)
                        try {
                            $dstRect = New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)
                            $gfx.DrawImage($srcBmp, $dstRect, $cropRect, [System.Drawing.GraphicsUnit]::Pixel)
                        } finally {
                            $gfx.Dispose()
                        }
                        $dstBmp.Save($DestinationPath, [System.Drawing.Imaging.ImageFormat]::Png)
                    } finally {
                        $dstBmp.Dispose()
                    }
                    $cropResult = [pscustomobject]@{
                        Cropped = $true
                        Left    = $left
                        Top     = $top
                        Width   = $cropW
                        Height  = $cropH
                    }
                }
            }
        }
        if ($null -eq $cropResult) {
            $cropResult = [pscustomobject]@{
                Cropped = $false
                Left    = 0
                Top     = 0
                Width   = $imgW
                Height  = $imgH
            }
        }
    } finally {
        $srcBmp.Dispose()
    }

    if (-not $cropResult.Cropped) {
        Copy-Item -LiteralPath $SourcePath -Destination $DestinationPath -Force
    }
    return $cropResult
}

function Resolve-WindowsZipPath {
    param(
        [string]$ExplicitZip,
        [string]$Tag,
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
        throw "No -ZipPath supplied and gh CLI is not available to download Windows release/CI bundle."
    }

    # Prefer official Release asset (e.g. v3.1.0) when no PR number is specified.
    if (-not $PrNum -and $Tag) {
        Write-Host "Trying to download jinhua_assistant-windows-x64.zip from Release $Tag ..."
        $relRes = Invoke-GhCapture -GhArgs @("release", "download", $Tag, "--pattern", "jinhua_assistant-windows-x64.zip", "--dir", $DownloadDir, "--clobber")
        if ($relRes.ExitCode -eq 0 -and (Test-Path -LiteralPath $expectedZip)) {
            return $expectedZip
        }
        Write-Host "Release $Tag download skipped/failed ($($relRes.Output)); falling back to latest successful ci_cd.yml artifact."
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
            throw "Failed to resolve GitHub repository name via gh. Please pass -ZipPath explicitly."
        }
        $repoSlug = $repoRes.Output.Trim()

        $runsRes = Invoke-GhCapture -GhArgs @("run", "list", "--workflow", "ci_cd.yml", "--status", "success", "--limit", "20", "--json", "databaseId,event")
        if ($runsRes.ExitCode -ne 0) {
            throw "Failed to list successful ci_cd.yml runs via gh. Please pass -ZipPath explicitly."
        }
        $parsedRuns = $runsRes.Output | ConvertFrom-Json
        $runs = @($parsedRuns)
        foreach ($r in $runs) {
            $candId = [string]$r.databaseId
            if (-not $candId) { continue }
            $artRes = Invoke-GhCapture -GhArgs @("api", "repos/$repoSlug/actions/runs/$candId/artifacts")
            if ($artRes.ExitCode -ne 0) { continue }
            $artObj = $artRes.Output | ConvertFrom-Json
            if ($artObj -and $artObj.artifacts) {
                $winArt = @(@($artObj.artifacts) | Where-Object { $_.name -eq "windows-zip" -and -not $_.expired })
                if ($winArt.Count -gt 0) {
                    $runId = $candId
                    break
                }
            }
        }
    }

    if (-not $runId) {
        throw "Could not locate a Windows bundle from Release '$Tag' or recent ci_cd.yml runs. Please pass -ZipPath explicitly."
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

$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$guestScriptHostPath = Join-Path $scriptDir "guest_windows_promo.ps1"
if (-not (Test-Path -LiteralPath $guestScriptHostPath)) {
    throw "Missing guest promo script: $guestScriptHostPath"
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
    @{ Name = "vmcli_path"; Val = $vmcliPath },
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
if (-not (Test-Path -LiteralPath $vmcliPath)) {
    throw "vmcli.exe not found: $vmcliPath"
}
if (-not (Test-Path -LiteralPath $vmxPath)) {
    throw "VMX file not found: $vmxPath"
}

if (-not (Test-Path -LiteralPath $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
}
$absOutDir = (Resolve-Path -LiteralPath $OutDir).Path
$downloadDir = Join-Path (Split-Path -Path $absOutDir -Parent) "downloads"
$tempHelperDir = Join-Path $absOutDir "_win_promo_helpers"
if (-not (Test-Path -LiteralPath $tempHelperDir)) {
    New-Item -ItemType Directory -Path $tempHelperDir -Force | Out-Null
}

$screenshotHostPath = Join-Path $absOutDir "windows_01_schedule_desktop.png"
$fullScreenHostPath = Join-Path $tempHelperDir "windows_fullscreen_mks.png"
$resultHostPath = Join-Path $absOutDir "windows_promo_result.json"

$resolvedZip = Resolve-WindowsZipPath -ExplicitZip $ZipPath -Tag $ReleaseTag -PrNum $PrNumber -DownloadDir $downloadDir
$runId = (Get-Date).ToString("yyyyMMdd_HHmmss") + "_" + ([Guid]::NewGuid().ToString("N").Substring(0, 6))
$sharedRunHostDir = Join-Path $sharedHostDir "jinhua_promo_$runId"
$sharedRunGuestDir = "$sharedGuestUnc\jinhua_promo_$runId"
$vmStartedByUs = $false
$finalExitCode = 1

try {
    if (Test-VmRunning -VmRunExe $vmrunPath -VmxFile $vmxPath) {
        Write-Host "Stopping running VM before reverting snapshot..."
        $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("stop", $vmxPath, "soft") -AllowFailure
        Start-Sleep -Seconds 3
    }

    Write-Host "Reverting VM to snapshot '$effectiveSnapshot' ..."
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("revertToSnapshot", $vmxPath, $effectiveSnapshot)

    Write-Host "Starting VM (nogui) ..."
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("start", $vmxPath, "nogui")
    $vmStartedByUs = $true

    if (-not (Wait-ForGuestReady -VmRunExe $vmrunPath -VmxFile $vmxPath -GuestUser $guestUser -GuestPass $guestPass -TimeoutSeconds $ToolsTimeoutSeconds)) {
        throw "Timed out waiting for guest VMware Tools / fileExistsInGuest readiness (${ToolsTimeoutSeconds}s)."
    }

    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "createDirectoryInGuest", $vmxPath, "C:\vm-setup") -AllowFailure

    # Unattended desktop session guard (volatile one-shot AutoAdminLogon; never updates snapshot).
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

    New-Item -ItemType Directory -Path $sharedRunHostDir -Force | Out-Null
    $sharedZipHost = Join-Path $sharedRunHostDir "jinhua_assistant-windows-x64.zip"
    Copy-Item -LiteralPath $resolvedZip -Destination $sharedZipHost -Force

    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $guestScriptHostPath, "C:\vm-setup\guest_windows_promo.ps1")

    $guestZipSource = "$sharedRunGuestDir\jinhua_assistant-windows-x64.zip"
    $guestShotPath = "$sharedRunGuestDir\windows_01_schedule_desktop.png"
    $guestResultPath = "C:\vm-setup\windows_promo_result.json"
    $guestDoneSignalPath = "C:\vm-setup\promo_done.txt"
    $guestLauncherHost = Join-Path $tempHelperDir "run_guest_promo.ps1"
    $guestLauncherContent = @"
& 'C:\vm-setup\guest_windows_promo.ps1' ``
  -ZipSourcePath '$(Escape-PsSingleQuote $guestZipSource)' ``
  -ScreenshotOutPath '$(Escape-PsSingleQuote $guestShotPath)' ``
  -ReportOutPath '$guestResultPath' ``
  -DoneSignalPath '$guestDoneSignalPath' ``
  -WorkDir 'C:\vm-test\jinhua_promo' ``
  -PostReadyWaitSeconds 6 ``
  -HoldTimeoutSeconds 30
"@
    Write-Utf8NoBom -Path $guestLauncherHost -Text $guestLauncherContent
    $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $guestLauncherHost, "C:\vm-setup\run_guest_promo.ps1")

    Write-Host "Running guest_windows_promo.ps1 in interactive guest session..."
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
        "C:\vm-setup\run_guest_promo.ps1"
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
        throw "Failed to launch guest_windows_promo.ps1 interactively after $maxLaunchAttempts attempts: $lastLaunchOutput"
    }

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $resultCopied = $false
    while ($sw.Elapsed.TotalSeconds -lt $GuestTimeoutSeconds) {
        $resCheck = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "fileExistsInGuest", $vmxPath, $guestResultPath) -AllowFailure
        if ($resCheck.ExitCode -eq 0 -and $resCheck.Output -match "exists") {
            $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromGuestToHost", $vmxPath, $guestResultPath, $resultHostPath)
            $resultCopied = $true
            break
        }
        Start-Sleep -Seconds 2
    }

    if (-not $resultCopied) {
        throw "Timed out waiting for guest windows_promo_result.json (${GuestTimeoutSeconds}s)."
    }

    $guestResult = Get-Content -LiteralPath $resultHostPath -Raw -Encoding UTF8 | ConvertFrom-Json
    try {
        # Capture real GPU framebuffer from host while VM is running and app is foregrounded.
        Write-Host "Capturing full-screen guest display via vmcli MKS captureScreenshot..."
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $mksOutput = & $vmcliPath $vmxPath MKS captureScreenshot $fullScreenHostPath 2>&1
            $mksCode = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
        if ($mksCode -ne 0 -or -not (Test-Path -LiteralPath $fullScreenHostPath)) {
            $mksText = ($mksOutput | Out-String).Trim()
            throw "vmcli MKS captureScreenshot failed (exit=$mksCode): $mksText"
        }

        $cropInfo = Save-CroppedWindowScreenshot `
            -SourcePath $fullScreenHostPath `
            -DestinationPath $screenshotHostPath `
            -WindowLeft $guestResult.window_left `
            -WindowTop $guestResult.window_top `
            -WindowWidth $guestResult.window_width `
            -WindowHeight $guestResult.window_height

        if ($cropInfo.Cropped) {
            Write-Host "Cropped Windows promo screenshot: ($($cropInfo.Left), $($cropInfo.Top), $($cropInfo.Width)x$($cropInfo.Height)) -> $screenshotHostPath"
        } else {
            Write-Host "Window bounds invalid; copied full-screen MKS screenshot ($($cropInfo.Width)x$($cropInfo.Height)) -> $screenshotHostPath"
        }
    } finally {
        # Signal guest that capture/crop is done so it can close jinhua_assistant.exe cleanly.
        $doneSignalHost = Join-Path $tempHelperDir "promo_done.txt"
        Write-Utf8NoBom -Path $doneSignalHost -Text "DONE"
        $null = Invoke-VmRun -VmRunExe $vmrunPath -VmArgs @("-gu", $guestUser, "-gp", $guestPass, "copyFileFromHostToGuest", $vmxPath, $doneSignalHost, $guestDoneSignalPath) -AllowFailure
        Start-Sleep -Seconds 2
    }

    if ($guestResult.status -eq "PASS" -and (Test-Path -LiteralPath $screenshotHostPath)) {
        Write-Host "Captured Windows promo screenshot: $screenshotHostPath"
        $finalExitCode = 0
    } else {
        $finalExitCode = 1
    }
} catch {
    $errMsg = $_.Exception.Message
    Write-Error "Windows promo capture failed: $errMsg" -ErrorAction Continue
    $fallback = [ordered]@{
        status     = "FAIL"
        snapshot   = $effectiveSnapshot
        errors     = @($errMsg)
        screenshot = if (Test-Path -LiteralPath $screenshotHostPath) { $screenshotHostPath } else { "" }
    } | ConvertTo-Json -Depth 4
    Write-Utf8NoBom -Path $resultHostPath -Text $fallback
    $finalExitCode = 1
} finally {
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
