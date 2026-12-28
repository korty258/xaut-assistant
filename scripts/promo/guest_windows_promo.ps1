param(
    [Parameter(Mandatory = $true)]
    [string]$ZipSourcePath,

    [string]$ScreenshotOutPath = "",

    [Parameter(Mandatory = $true)]
    [string]$ReportOutPath,

    [string]$WorkDir = "C:\vm-test\jinhua_promo",

    [string]$DoneSignalPath = "C:\vm-setup\promo_done.txt",

    [int]$ColdStartTimeoutSeconds = 25,

    [int]$PostReadyWaitSeconds = 6,

    [int]$CryptoUpgradeTimeoutSeconds = 20,

    [int]$HoldTimeoutSeconds = 30
)

$ErrorActionPreference = "Stop"

function Decode-U {
    param([Parameter(Mandatory = $true)][string]$Text)
    return [System.Text.RegularExpressions.Regex]::Unescape($Text)
}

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

function Stop-JinhuaProcesses {
    $procs = Get-Process -Name "jinhua_assistant" -ErrorAction SilentlyContinue
    foreach ($p in $procs) {
        try {
            if ($p.MainWindowHandle -ne [IntPtr]::Zero) {
                $null = $p.CloseMainWindow()
                $null = $p.WaitForExit(3000)
            }
        } catch {
            # Ignore close failure and fall back to force stop.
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

function Get-SemesterStartMonday {
    param([int]$CurrentWeek = 12)
    $today = (Get-Date).Date
    # DayOfWeek: Sunday=0, Monday=1, ..., Saturday=6 -> offset since Monday (0..6)
    $dowOffset = (([int]$today.DayOfWeek) + 6) % 7
    $thisMonday = $today.AddDays(-$dowOffset)
    return $thisMonday.AddDays(-(($CurrentWeek - 1) * 7))
}

function Build-PromoSharedPreferencesJson {
    $currentWeek = 12
    $startMonday = Get-SemesterStartMonday -CurrentWeek $currentWeek
    $today = (Get-Date).Date
    $weeksAll = @(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16)

    # 100% synthetic XAUT engineering courses (Mon-Fri, Sat/Sun empty, fixed 6/13 sections).
    $courses = @(
        [ordered]@{
            name         = Decode-U "\u9ad8\u7b49\u6570\u5b66(\u4e0a)"
            teacher      = Decode-U "\u5f20\u6559\u6388"
            room         = Decode-U "\u66f2\u6c5f\u6821\u533a \u655910-302"
            day          = 1
            startSection = 1
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[01-02\u8282]"
        },
        [ordered]@{
            name         = Decode-U "\u7535\u8def\u57fa\u7840"
            teacher      = Decode-U "\u674e\u8001\u5e08"
            room         = Decode-U "\u91d1\u82b1\u6821\u533a \u65593-205"
            day          = 1
            startSection = 7
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[07-08\u8282]"
        },
        [ordered]@{
            name         = Decode-U "\u5927\u5b66\u7269\u7406(\u4e0b)"
            teacher      = Decode-U "\u738b\u6559\u6388"
            room         = Decode-U "\u66f2\u6c5f\u6821\u533a \u65596-104"
            day          = 2
            startSection = 3
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[03-04\u8282]"
        },
        [ordered]@{
            name         = Decode-U "C\u8bed\u8a00\u7a0b\u5e8f\u8bbe\u8ba1"
            teacher      = Decode-U "\u9648\u8001\u5e08"
            room         = Decode-U "\u66f2\u6c5f\u6821\u533a \u7efc\u5408\u697c\u673a\u623f304"
            day          = 2
            startSection = 7
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[07-08\u8282]"
        },
        [ordered]@{
            name         = Decode-U "\u5de5\u7a0b\u529b\u5b66A"
            teacher      = Decode-U "\u5218\u6559\u6388"
            room         = Decode-U "\u91d1\u82b1\u6821\u533a \u65592-301"
            day          = 3
            startSection = 1
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[01-02\u8282]"
        },
        [ordered]@{
            name         = Decode-U "\u5f62\u52bf\u4e0e\u653f\u7b563"
            teacher      = Decode-U "\u8d75\u8001\u5e08"
            room         = Decode-U "\u66f2\u6c5f\u6821\u533a \u655910-101"
            day          = 3
            startSection = 11
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[11-12\u8282]"
        },
        [ordered]@{
            name         = Decode-U "\u6982\u7387\u8bba\u4e0e\u6570\u7406\u7edf\u8ba1"
            teacher      = Decode-U "\u5468\u6559\u6388"
            room         = Decode-U "\u91d1\u82b1\u6821\u533a \u65593-108"
            day          = 4
            startSection = 3
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[03-04\u8282]"
        },
        [ordered]@{
            name         = Decode-U "\u5927\u5b66\u82f1\u8bed(\u4e09)"
            teacher      = Decode-U "\u5b59\u8001\u5e08"
            room         = Decode-U "\u66f2\u6c5f\u6821\u533a \u65598-206"
            day          = 5
            startSection = 1
            stepCount    = 2
            weeks        = $weeksAll
            rawWeekStr   = Decode-U "1-16(\u5468)[01-02\u8282]"
        }
    )

    # 10 synthetic grades matching Android capture test (no -1 GPA sentinel).
    $grades = @(
        [ordered]@{ semester = "2026-2027-1"; courseCode = "MATH2011"; courseName = Decode-U "\u9ad8\u7b49\u6570\u5b66(\u4e0a)"; score = "95"; credit = 5.0; gpa = 5.0; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2026-2027-1"; courseCode = "PHYS2021"; courseName = Decode-U "\u5927\u5b66\u7269\u7406(\u4e0b)"; score = "91"; credit = 4.0; gpa = 4.6; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2026-2027-1"; courseCode = "ELEC2104"; courseName = Decode-U "\u7535\u8def\u57fa\u7840"; score = "88"; credit = 4.0; gpa = 4.3; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2026-2027-1"; courseCode = "ENGL2003"; courseName = Decode-U "\u5927\u5b66\u82f1\u8bed(\u4e09)"; score = "86"; credit = 3.0; gpa = 4.1; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2025-2026-2"; courseCode = "CSEN1032"; courseName = Decode-U "C\u8bed\u8a00\u7a0b\u5e8f\u8bbe\u8ba1"; score = Decode-U "\u4f18"; credit = 3.5; gpa = 4.5; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2025-2026-2"; courseCode = "MECH1108"; courseName = Decode-U "\u5de5\u7a0b\u529b\u5b66A"; score = "84"; credit = 3.5; gpa = 3.9; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2025-2026-2"; courseCode = "MATH1045"; courseName = Decode-U "\u6982\u7387\u8bba\u4e0e\u6570\u7406\u7edf\u8ba1"; score = "82"; credit = 3.0; gpa = 3.7; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2025-2026-2"; courseCode = "HIST1012"; courseName = Decode-U "\u5de5\u7a0b\u4f26\u7406\u4e0e\u89c4\u8303"; score = Decode-U "\u826f"; credit = 2.0; gpa = 3.5; category = Decode-U "\u9009\u4fee"; examType = Decode-U "\u8003\u67e5" },
        [ordered]@{ semester = "2025-2026-1"; courseCode = "MATH1008"; courseName = Decode-U "\u7ebf\u6027\u4ee3\u6570"; score = "89"; credit = 2.5; gpa = 4.4; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u8bd5" },
        [ordered]@{ semester = "2025-2026-1"; courseCode = "PRAC1001"; courseName = Decode-U "\u5de5\u7a0b\u8ba4\u77e5\u5b9e\u8df5"; score = Decode-U "\u5408\u683c"; credit = 1.5; gpa = 0.0; category = Decode-U "\u5fc5\u4fee"; examType = Decode-U "\u8003\u67e5" }
    )

    # 5 synthetic exams relative to today (strictly zero seat number fields).
    $exams = @(
        [ordered]@{ campus = Decode-U "\u91d1\u82b1\u6821\u533a"; batch = Decode-U "\u7b2c1\u6279\u6b21"; courseCode = "ELEC2104"; courseName = Decode-U "\u7535\u8def\u57fa\u7840"; teacher = Decode-U "\u674e\u8001\u5e08"; examTime = "$($today.ToString('yyyy-MM-dd')) 14:30~16:30"; room = Decode-U "\u65593-205" },
        [ordered]@{ campus = Decode-U "\u66f2\u6c5f\u6821\u533a"; batch = Decode-U "\u7b2c1\u6279\u6b21"; courseCode = "MATH2011"; courseName = Decode-U "\u9ad8\u7b49\u6570\u5b66(\u4e0a)"; teacher = Decode-U "\u5f20\u6559\u6388"; examTime = "$($today.AddDays(1).ToString('yyyy-MM-dd')) 09:00~11:00"; room = Decode-U "\u655910-302" },
        [ordered]@{ campus = Decode-U "\u66f2\u6c5f\u6821\u533a"; batch = Decode-U "\u7b2c2\u6279\u6b21"; courseCode = "PHYS2021"; courseName = Decode-U "\u5927\u5b66\u7269\u7406(\u4e0b)"; teacher = Decode-U "\u738b\u6559\u6388"; examTime = "$($today.AddDays(3).ToString('yyyy-MM-dd')) 14:30~16:30"; room = Decode-U "\u65596-104" },
        [ordered]@{ campus = Decode-U "\u91d1\u82b1\u6821\u533a"; batch = Decode-U "\u7b2c2\u6279\u6b21"; courseCode = "MECH1108"; courseName = Decode-U "\u5de5\u7a0b\u529b\u5b66A"; teacher = Decode-U "\u5218\u6559\u6388"; examTime = "$($today.AddDays(6).ToString('yyyy-MM-dd')) 09:00~11:00"; room = Decode-U "\u65592-301" },
        [ordered]@{ campus = Decode-U "\u66f2\u6c5f\u6821\u533a"; batch = Decode-U "\u7b2c1\u6279\u6b21"; courseCode = "ENGL2003"; courseName = Decode-U "\u5927\u5b66\u82f1\u8bed(\u4e09)"; teacher = Decode-U "\u5b59\u8001\u5e08"; examTime = "$($today.AddDays(-4).ToString('yyyy-MM-dd')) 09:00~11:00"; room = Decode-U "\u65598-206" }
    )

    $coursesJson = ConvertTo-Json -InputObject $courses -Depth 5 -Compress
    $gradesJson = ConvertTo-Json -InputObject $grades -Depth 5 -Compress
    $examsJson = ConvertTo-Json -InputObject $exams -Depth 5 -Compress

    $prefs = [ordered]@{
        "flutter.jinhua_legal_terms_version"  = "2026-11-06.v7"
        # Use classic_material on Windows VMware SVGA 3D: liquid_glass GlassScaffold/GlassTabBar
        # stalls to a blank white swapchain surface even with reduce_transparency=true.
        "flutter.jinhua_ui_style_v1"          = "classic_material"
        "flutter.xaut_semester_start_date"    = $startMonday.ToString("yyyy-MM-dd")
        "flutter.xaut_semester_name"          = "2026-2027-1"
        "flutter.xaut_current_week"           = 1
        "flutter.xaut_only_current_week"      = $true
        "flutter.xaut_auto_hide_empty_weekend" = $true
        "flutter.xaut_cached_courses"         = $coursesJson
        "flutter.xaut_cached_grades"          = $gradesJson
        "flutter.xaut_cached_exams"           = $examsJson
    }

    return (ConvertTo-Json -InputObject $prefs -Depth 5 -Compress)
}

function Initialize-WindowCaptureType {
    if ("PromoWinCapture" -as [type]) {
        return
    }
    Add-Type -AssemblyName System.Drawing
    $csharp = @'
using System;
using System.Drawing;
using System.Runtime.InteropServices;

public static class PromoWinCapture {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out RECT pvAttribute, int cbAttribute);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    private static extern bool SetCursorPos(int X, int Y);

    private const int DWMWA_EXTENDED_FRAME_BOUNDS = 9;
    private const int SW_RESTORE = 9;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_NOZORDER = 0x0004;
    private const uint SWP_NOACTIVATE = 0x0010;

    public static void MoveCursorAway() {
        SetCursorPos(0, 0);
    }

    public static void FocusWindow(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero) return;
        ShowWindow(hwnd, SW_RESTORE);
        BringWindowToTop(hwnd);
        SetForegroundWindow(hwnd);
    }

    public static bool NudgeResizeRedraw(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero) return false;
        RECT r;
        if (!GetWindowRect(hwnd, out r)) return false;
        int w = r.Right - r.Left;
        int h = r.Bottom - r.Top;
        if (w <= 0 || h <= 0) return false;
        bool grew = SetWindowPos(hwnd, IntPtr.Zero, 0, 0, w + 2, h, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
        System.Threading.Thread.Sleep(500);
        bool restored = SetWindowPos(hwnd, IntPtr.Zero, 0, 0, w, h, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
        return grew && restored;
    }

    public static Rectangle GetWindowBounds(IntPtr hwnd) {
        RECT r;
        int hr = DwmGetWindowAttribute(hwnd, DWMWA_EXTENDED_FRAME_BOUNDS, out r, Marshal.SizeOf(typeof(RECT)));
        if (hr != 0 || r.Right <= r.Left || r.Bottom <= r.Top) {
            if (!GetWindowRect(hwnd, out r)) {
                return Rectangle.Empty;
            }
        }
        int w = r.Right - r.Left;
        int h = r.Bottom - r.Top;
        if (w <= 0 || h <= 0) return Rectangle.Empty;
        return new Rectangle(r.Left, r.Top, w, h);
    }
}
'@
    Add-Type -TypeDefinition $csharp -ReferencedAssemblies System.Drawing
}

function Get-PrefsDiagnostics {
    param([string]$PrefsJsonText)
    $diag = [ordered]@{
        parsed       = $false
        current_week = $null
        key_prefixes = [ordered]@{}
    }
    if ([string]::IsNullOrWhiteSpace($PrefsJsonText)) {
        return $diag
    }
    try {
        $obj = $PrefsJsonText | ConvertFrom-Json
        $diag.parsed = $true
        foreach ($prop in $obj.PSObject.Properties) {
            $k = [string]$prop.Name
            $v = $prop.Value
            if ($k -eq "flutter.xaut_current_week") {
                $diag.current_week = $v
            }
            if ($null -eq $v) {
                $diag.key_prefixes[$k] = "<null>"
            } elseif ($v -is [string]) {
                if ($v.StartsWith("ENC:v2:")) {
                    $diag.key_prefixes[$k] = "ENC:v2:(len=$($v.Length))"
                } elseif ($v.Length -gt 40) {
                    $diag.key_prefixes[$k] = $v.Substring(0, 24) + "...(len=$($v.Length))"
                } else {
                    $diag.key_prefixes[$k] = $v
                }
            } else {
                $diag.key_prefixes[$k] = $v
            }
        }
    } catch {
        $diag.key_prefixes["_parse_error"] = $_.Exception.Message
    }
    return $diag
}

$ExpectedTitle = Decode-U "\u91d1\u82b1\u52a9\u624b"
$ExpectedExeName = "jinhua_assistant.exe"
$LocalZipPath = "C:\vm-test\promo_pkg.zip"
$StartTime = Get-Date
$reportWritten = $false

$result = [ordered]@{
    status                = "FAIL"
    started_at            = $StartTime.ToString("o")
    finished_at           = ""
    zip_source_path       = $ZipSourcePath
    screenshot_out_path   = $ScreenshotOutPath
    capture_mode          = "none"
    window_left           = 0
    window_top            = 0
    window_width          = 0
    window_height         = 0
    expected_title_found  = $false
    prefs_injected        = $false
    crypto_upgraded       = $false
    initial_current_week  = 1
    observed_current_week = $null
    week_synced_to_12     = $false
    resize_nudges         = 0
    prefs_key_prefixes    = [ordered]@{}
    upgrade_wait_ms       = 0
    done_signal_received  = $false
    warning               = ""
    errors                = @()
}

try {
    Stop-JinhuaProcesses

    if ($DoneSignalPath -and (Test-Path -LiteralPath $DoneSignalPath)) {
        Remove-Item -LiteralPath $DoneSignalPath -Force -ErrorAction SilentlyContinue
    }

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

    $exePath = Join-Path $WorkDir $ExpectedExeName
    if (-not (Test-Path -LiteralPath $exePath)) {
        throw "Missing executable in unpacked archive: $exePath"
    }

    # Inject synthetic shared_preferences.json before launching app.
    $appDataDir = Join-Path $env:APPDATA ("Jinhua Assistant OpenSource Community\" + $ExpectedTitle)
    if (-not (Test-Path -LiteralPath $appDataDir)) {
        New-Item -ItemType Directory -Path $appDataDir -Force | Out-Null
    }
    $prefsPath = Join-Path $appDataDir "shared_preferences.json"
    $prefsContent = Build-PromoSharedPreferencesJson
    Write-Utf8NoBom -Path $prefsPath -Text $prefsContent
    $result.prefs_injected = $true

    # Launch jinhua_assistant.exe and wait for main window title.
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $mainProc = Start-Process -FilePath $exePath -WorkingDirectory $WorkDir -PassThru
    $windowFound = $false
    $hwnd = [IntPtr]::Zero
    $timeoutMs = $ColdStartTimeoutSeconds * 1000

    while ($sw.ElapsedMilliseconds -lt $timeoutMs) {
        Start-Sleep -Milliseconds 150
        if ($mainProc.HasExited) {
            throw "jinhua_assistant.exe exited prematurely with code $($mainProc.ExitCode)"
        }
        $candidates = Get-Process -Name "jinhua_assistant" -ErrorAction SilentlyContinue
        foreach ($cand in $candidates) {
            try {
                $cand.Refresh()
                $title = [string]$cand.MainWindowTitle
                if ($cand.MainWindowHandle -ne [IntPtr]::Zero -and $title -like "*$ExpectedTitle*") {
                    $hwnd = $cand.MainWindowHandle
                    $windowFound = $true
                    $result.expected_title_found = $true
                    break
                }
            } catch {
                # Handle may be refreshing.
            }
        }
        if ($windowFound) {
            break
        }
    }

    if (-not $windowFound) {
        throw "Timed out waiting for main window title within ${ColdStartTimeoutSeconds}s"
    }

    # Immediately bring app window to the foreground to prevent DWM/Flutter frame throttling.
    Initialize-WindowCaptureType
    [PromoWinCapture]::MoveCursorAway()
    [PromoWinCapture]::FocusWindow($hwnd)

    # Poll shared_preferences.json until transparent encryption upgrade ("ENC:v2:")
    # AND ScheduleProvider._init() rewrites xaut_current_week from 1 to 12.
    $upgradeSw = [System.Diagnostics.Stopwatch]::StartNew()
    $cryptoUpgraded = $false
    $weekSyncedTo12 = $false
    $lastPrefsText = ""
    $upgradeTimeoutMs = $CryptoUpgradeTimeoutSeconds * 1000
    while ($upgradeSw.ElapsedMilliseconds -lt $upgradeTimeoutMs) {
        if ($mainProc.HasExited) {
            throw "jinhua_assistant.exe exited prematurely with code $($mainProc.ExitCode)"
        }
        try {
            if (Test-Path -LiteralPath $prefsPath) {
                $curPrefs = [System.IO.File]::ReadAllText($prefsPath, [System.Text.Encoding]::UTF8)
                if ($curPrefs) {
                    $lastPrefsText = $curPrefs
                    if ($curPrefs.Contains("ENC:v2:")) {
                        $cryptoUpgraded = $true
                    }
                    $diag = Get-PrefsDiagnostics -PrefsJsonText $curPrefs
                    if ($diag.parsed -and $null -ne $diag.current_week) {
                        $result.observed_current_week = $diag.current_week
                        if ([int]$diag.current_week -eq 12) {
                            $weekSyncedTo12 = $true
                        }
                    }
                    if ($cryptoUpgraded -and $weekSyncedTo12) {
                        break
                    }
                }
            }
        } catch {
            # File may be briefly locked while Flutter writes updated prefs.
        }
        Start-Sleep -Milliseconds 500
    }
    $upgradeSw.Stop()
    $result.crypto_upgraded = [bool]$cryptoUpgraded
    $result.week_synced_to_12 = [bool]$weekSyncedTo12
    $result.upgrade_wait_ms = [int]$upgradeSw.ElapsedMilliseconds

    # Wait for Flutter DirectComposition frame to settle while staying in the foreground.
    if ($PostReadyWaitSeconds -gt 0) {
        Start-Sleep -Seconds $PostReadyWaitSeconds
    }
    if ($mainProc.HasExited) {
        throw "jinhua_assistant.exe exited prematurely with code $($mainProc.ExitCode)"
    }

    # Force WM_SIZE redraws to bypass VMware nogui missing VBlank frame-2 stalls.
    Start-Sleep -Milliseconds 1500
    if ([PromoWinCapture]::NudgeResizeRedraw($hwnd)) { $result.resize_nudges++ }
    Start-Sleep -Milliseconds 1500
    if ([PromoWinCapture]::NudgeResizeRedraw($hwnd)) { $result.resize_nudges++ }
    Start-Sleep -Milliseconds 2000

    # Refresh sanitized prefs snapshot right before reporting.
    try {
        if (Test-Path -LiteralPath $prefsPath) {
            $lastPrefsText = [System.IO.File]::ReadAllText($prefsPath, [System.Text.Encoding]::UTF8)
        }
    } catch {
        # Keep previous snapshot if locked.
    }
    $finalDiag = Get-PrefsDiagnostics -PrefsJsonText $lastPrefsText
    if ($finalDiag.parsed -and $null -ne $finalDiag.current_week) {
        $result.observed_current_week = $finalDiag.current_week
        $result.week_synced_to_12 = ([int]$finalDiag.current_week -eq 12)
    }
    $result.prefs_key_prefixes = $finalDiag.key_prefixes

    if ($mainProc.HasExited) {
        throw "jinhua_assistant.exe exited prematurely with code $($mainProc.ExitCode)"
    }

    [PromoWinCapture]::MoveCursorAway()
    [PromoWinCapture]::FocusWindow($hwnd)
    $bounds = [PromoWinCapture]::GetWindowBounds($hwnd)
    if ($bounds -ne [System.Drawing.Rectangle]::Empty -and $bounds.Width -ge 300 -and $bounds.Height -ge 200) {
        $result.window_left = [int]$bounds.Left
        $result.window_top = [int]$bounds.Top
        $result.window_width = [int]$bounds.Width
        $result.window_height = [int]$bounds.Height
    } else {
        $result.warning = "Window bounds invalid or too small; host should fall back to full-screen MKS screenshot."
        $result.window_left = 0
        $result.window_top = 0
        $result.window_width = 0
        $result.window_height = 0
    }

    # Publish ready report atomically while keeping jinhua_assistant.exe open in the foreground
    # for the host to capture via `vmcli MKS captureScreenshot` and crop to these coordinates.
    $result.capture_mode = "mks_crop_ready"
    $result.status = "PASS"
    $result.finished_at = (Get-Date).ToString("o")
    $reportTmpPath = "$ReportOutPath.tmp"
    Write-Utf8NoBom -Path $reportTmpPath -Text ($result | ConvertTo-Json -Depth 5)
    Move-Item -LiteralPath $reportTmpPath -Destination $ReportOutPath -Force
    $reportWritten = $true

    # Keep the app window alive in the foreground until host signals completion or times out.
    $holdSw = [System.Diagnostics.Stopwatch]::StartNew()
    $holdTimeoutMs = $HoldTimeoutSeconds * 1000
    while ($holdSw.ElapsedMilliseconds -lt $holdTimeoutMs) {
        if ($DoneSignalPath -and (Test-Path -LiteralPath $DoneSignalPath)) {
            $result.done_signal_received = $true
            break
        }
        Start-Sleep -Milliseconds 500
    }
    $holdSw.Stop()
} catch {
    $msg = $_.Exception.Message
    if (-not ($result.errors -contains $msg)) {
        $result.errors += $msg
    }
    $result.status = "FAIL"
} finally {
    Stop-JinhuaProcesses
    if (-not $reportWritten) {
        $result.finished_at = (Get-Date).ToString("o")
        $jsonText = $result | ConvertTo-Json -Depth 5
        Write-Utf8NoBom -Path $ReportOutPath -Text $jsonText
    }
}

if ($result.status -eq "PASS") {
    exit 0
} else {
    exit 1
}
