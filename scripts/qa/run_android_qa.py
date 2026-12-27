#!/usr/bin/env python3
"""Android Studio AVD pre-release E2E & GPU performance QA runner.

Standard-library only. Compatible with Windows and Linux.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

PACKAGE_NAME = "io.github.korty258.jinhua_assistant"
MAIN_ACTIVITY = f"{PACKAGE_NAME}/.MainActivity"

ERROR_KEYWORDS = (
    "FATAL EXCEPTION",
    "FlutterError",
    "Unhandled Exception",
)


def detect_android_tool(tool_name: str, configured_path: str = "") -> str | None:
    """Resolve adb or emulator path: config -> PATH -> SDK env -> Windows default."""
    if configured_path and not configured_path.startswith("<"):
        candidate = Path(configured_path)
        if candidate.is_file():
            return str(candidate)

    exe_suffix = ".exe" if os.name == "nt" else ""
    target_names = [tool_name]
    if exe_suffix and not tool_name.lower().endswith(exe_suffix):
        target_names.insert(0, f"{tool_name}{exe_suffix}")

    for name in target_names:
        found = shutil.which(name)
        if found:
            return found

    subdir = "platform-tools" if "adb" in tool_name.lower() else "emulator"
    sdk_roots: list[Path] = []
    for env_key in ("ANDROID_HOME", "ANDROID_SDK_ROOT"):
        val = os.environ.get(env_key, "").strip()
        if val:
            sdk_roots.append(Path(val))

    local_app_data = os.environ.get("LOCALAPPDATA", "").strip()
    if local_app_data:
        sdk_roots.append(Path(local_app_data) / "Android" / "Sdk")

    for root in sdk_roots:
        for name in target_names:
            candidate = root / subdir / name
            if candidate.is_file():
                return str(candidate)
    return None


def parse_gfxinfo(raw_text: str) -> dict[str, Any]:
    """Parse `adb shell dumpsys gfxinfo <pkg>` output into numeric frame metrics."""
    metrics: dict[str, Any] = {
        "total_frames": 0,
        "janky_frames": 0,
        "jank_percent": 0.0,
        "p50_ms": 0.0,
        "p90_ms": 0.0,
        "p95_ms": 0.0,
        "p99_ms": 0.0,
        "parsed": False,
    }
    if not raw_text:
        return metrics

    total_m = re.search(r"Total frames rendered:\s*(\d+)", raw_text)
    if total_m:
        metrics["total_frames"] = int(total_m.group(1))
        metrics["parsed"] = True

    janky_m = re.search(
        r"Janky frames:\s*(\d+)\s*\(([0-9]+(?:\.[0-9]+)?)%\)",
        raw_text,
    )
    if janky_m:
        metrics["janky_frames"] = int(janky_m.group(1))
        metrics["jank_percent"] = float(janky_m.group(2))
        metrics["parsed"] = True

    for pct, key in (
        ("50th", "p50_ms"),
        ("90th", "p90_ms"),
        ("95th", "p95_ms"),
        ("99th", "p99_ms"),
    ):
        pm = re.search(rf"{pct} percentile:\s*([0-9]+(?:\.[0-9]+)?)ms", raw_text)
        if pm:
            metrics[key] = float(pm.group(1))
            metrics["parsed"] = True

    return metrics


def filter_logcat_errors(raw_logcat: str, max_entries: int = 40) -> list[str]:
    """Extract critical runtime crash/exception lines from `adb logcat -d *:E`."""
    if not raw_logcat:
        return []
    hits: list[str] = []
    for line in raw_logcat.splitlines():
        if any(kw in line for kw in ERROR_KEYWORDS):
            hits.append(line.strip())
            if len(hits) >= max_entries:
                break
    return hits


def check_arm64_abi_support(abilist_raw: str) -> bool:
    """Return True if device `ro.product.cpu.abilist` includes arm64-v8a."""
    if not abilist_raw:
        return False
    abis = [part.strip().lower() for part in abilist_raw.split(",") if part.strip()]
    return "arm64-v8a" in abis


def parse_am_start_total_time_ms(raw_output: str) -> int | None:
    """Parse `TotalTime: <ms>` from `adb shell am start -W`."""
    if not raw_output:
        return None
    m = re.search(r"TotalTime:\s*(\d+)", raw_output)
    if m:
        return int(m.group(1))
    return None


def _run_cmd(
    args: list[str],
    *,
    cwd: Path | None = None,
    timeout: int = 120,
    check: bool = False,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        args,
        cwd=str(cwd) if cwd else None,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=timeout,
        check=check,
    )


def _list_online_devices(adb_path: str) -> list[str]:
    res = _run_cmd([adb_path, "devices"], timeout=20)
    devices: list[str] = []
    for line in res.stdout.splitlines()[1:]:
        parts = line.strip().split()
        if len(parts) >= 2 and parts[1] == "device":
            devices.append(parts[0])
    return devices


def _list_avds(emulator_path: str) -> list[str]:
    res = _run_cmd([emulator_path, "-list-avds"], timeout=20)
    if res.returncode != 0:
        return []
    return [line.strip() for line in res.stdout.splitlines() if line.strip()]


def _wait_for_boot(adb_path: str, serial: str, timeout_s: int = 180) -> bool:
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        online = _list_online_devices(adb_path)
        if serial in online:
            res = _run_cmd(
                [adb_path, "-s", serial, "shell", "getprop", "sys.boot_completed"],
                timeout=15,
            )
            if res.stdout.strip() == "1":
                return True
        time.sleep(2.0)
    return False


def _stop_emulator_and_wait(adb_path: str, serial: str, timeout_s: int = 60) -> bool:
    _run_cmd([adb_path, "-s", serial, "emu", "kill"], timeout=20)
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        if serial not in _list_online_devices(adb_path):
            return True
        time.sleep(1.5)
    return False


def _download_pr_apk(pr_number: str, download_dir: Path) -> str | None:
    gh_path = shutil.which("gh")
    if not gh_path:
        return None
    download_dir.mkdir(parents=True, exist_ok=True)
    expected = download_dir / "jinhua_assistant-android-arm64.apk"
    if expected.is_file():
        return str(expected)

    checks = _run_cmd([gh_path, "pr", "checks", pr_number, "--json", "name,link"], timeout=30)
    if checks.returncode != 0:
        return None
    try:
        items = json.loads(checks.stdout)
    except json.JSONDecodeError:
        return None

    run_id = ""
    for item in items:
        link = str(item.get("link", ""))
        m = re.search(r"/actions/runs/(\d+)", link)
        if m:
            run_id = m.group(1)
            break
    if not run_id:
        return None

    dl = _run_cmd(
        [gh_path, "run", "download", run_id, "--name", "android-apk", "--dir", str(download_dir)],
        timeout=180,
    )
    if dl.returncode == 0 and expected.is_file():
        return str(expected)
    return None


DEFAULT_E2E_TIMEOUT_SECONDS = 900


def resolve_flutter_path(configured_path: str = "") -> str | None:
    """Resolve flutter executable: explicit config path first, then PATH."""
    if configured_path and not configured_path.startswith("<"):
        candidate = Path(configured_path)
        if candidate.is_file():
            return str(candidate)
    if os.name == "nt":
        return shutil.which("flutter.bat") or shutil.which("flutter")
    return shutil.which("flutter")


def _decode_timeout_stream(data: str | bytes | None) -> str:
    """Safely convert subprocess TimeoutExpired stdout/stderr payload to str."""
    if data is None:
        return ""
    if isinstance(data, bytes):
        return data.decode("utf-8", errors="replace")
    return data


def run_e2e_with_timeout(
    e2e_cmd: list[str],
    *,
    cwd: Path,
    android_dir: Path,
    timeout_s: int = DEFAULT_E2E_TIMEOUT_SECONDS,
) -> tuple[bool, int | None, bool, str]:
    """Run Flutter integration test, always persisting stdout/stderr even on timeout.

    Returns (passed, returncode, timed_out, error_message).
    """
    stdout_path = android_dir / "e2e_stdout.log"
    stderr_path = android_dir / "e2e_stderr.log"
    try:
        e2e_proc = _run_cmd(e2e_cmd, cwd=cwd, timeout=timeout_s)
        stdout_path.write_text(e2e_proc.stdout, encoding="utf-8")
        stderr_path.write_text(e2e_proc.stderr, encoding="utf-8")
        if e2e_proc.returncode == 0:
            return True, 0, False, ""
        return False, e2e_proc.returncode, False, f"Flutter integration test failed (exit={e2e_proc.returncode})."
    except subprocess.TimeoutExpired as exc:
        stdout_path.write_text(_decode_timeout_stream(exc.stdout), encoding="utf-8")
        stderr_path.write_text(_decode_timeout_stream(exc.stderr), encoding="utf-8")
        return False, None, True, f"Flutter integration test timed out after {timeout_s}s."


def build_main_debug_apk(
    flutter_path: str,
    app_dir: Path,
    *,
    timeout_s: int = 300,
) -> Path | None:
    """Build a debug APK whose Dart entry point is `lib/main.dart`."""
    cmd = [
        flutter_path,
        "build",
        "apk",
        "--debug",
        "--target=lib/main.dart",
        "--no-pub",
    ]
    try:
        proc = _run_cmd(cmd, cwd=app_dir, timeout=timeout_s)
    except (subprocess.TimeoutExpired, OSError):
        return None
    apk_path = app_dir / "build" / "app" / "outputs" / "flutter-apk" / "app-debug.apk"
    if proc.returncode == 0 and apk_path.is_file():
        return apk_path
    return None


def capture_live_app_screenshot(
    adb_path: str,
    serial: str,
    screenshot_path: Path,
    *,
    wait_seconds: float = 8.0,
    fallback_apk_path: Path | None = None,
    force_install: bool = False,
) -> bool:
    """Launch main activity, wait for rendering, capture PNG screenshot, and force-stop."""
    try:
        if force_install and fallback_apk_path is not None and fallback_apk_path.is_file():
            install_res = _run_cmd(
                [adb_path, "-s", serial, "install", "-r", str(fallback_apk_path)],
                timeout=120,
            )
            if install_res.returncode != 0:
                return False
        else:
            pm_res = _run_cmd(
                [adb_path, "-s", serial, "shell", "pm", "path", PACKAGE_NAME],
                timeout=15,
            )
            if not pm_res.stdout.strip():
                if fallback_apk_path is None or not fallback_apk_path.is_file():
                    return False
                install_res = _run_cmd(
                    [adb_path, "-s", serial, "install", "-r", str(fallback_apk_path)],
                    timeout=120,
                )
                if install_res.returncode != 0:
                    return False

        start_res = _run_cmd(
            [adb_path, "-s", serial, "shell", "am", "start", "-W", "-n", MAIN_ACTIVITY],
            timeout=60,
        )
        if start_res.returncode != 0:
            return False
        if wait_seconds > 0:
            time.sleep(wait_seconds)
        shot_proc = subprocess.run(
            [adb_path, "-s", serial, "exec-out", "screencap", "-p"],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=20,
            check=False,
        )
        if shot_proc.returncode == 0 and shot_proc.stdout.startswith(b"\x89PNG"):
            screenshot_path.parent.mkdir(parents=True, exist_ok=True)
            screenshot_path.write_bytes(shot_proc.stdout)
            return True
        return False
    finally:
        _run_cmd([adb_path, "-s", serial, "shell", "am", "force-stop", PACKAGE_NAME], timeout=15)


def _load_android_config(config_path: Path) -> dict[str, Any]:
    defaults: dict[str, Any] = {
        "avd_name": "",
        "device_serial": "",
        "adb_path": "",
        "emulator_path": "",
        "flutter_path": "",
        "emulator_args": ["-no-boot-anim", "-no-audio", "-gpu", "auto"],
        "stop_emulator_after_run": True,
        "jank_percent_threshold": 15.0,
        "p95_ms_threshold": 24.0,
    }
    if not config_path.is_file():
        return defaults
    raw = json.loads(config_path.read_text(encoding="utf-8"))
    android_cfg = raw.get("android", {}) if isinstance(raw, dict) else {}
    merged = dict(defaults)
    if isinstance(android_cfg, dict):
        merged.update(android_cfg)
    return merged


def run_android_qa(
    *,
    repo_root: Path,
    config_path: Path,
    report_dir: Path,
    apk_path: str = "",
    pr_number: str = "",
) -> dict[str, Any]:
    """Execute Android AVD QA suite and write android_result.json."""
    started_at = datetime.now(timezone.utc).isoformat()
    android_dir = report_dir / "android"
    android_dir.mkdir(parents=True, exist_ok=True)
    result_path = android_dir / "android_result.json"
    screenshot_path = android_dir / "app_screen.png"

    cfg = _load_android_config(config_path)
    adb_path = detect_android_tool("adb", str(cfg.get("adb_path", "")))
    emulator_path = detect_android_tool("emulator", str(cfg.get("emulator_path", "")))
    flutter_path = resolve_flutter_path(str(cfg.get("flutter_path", "")))

    result: dict[str, Any] = {
        "status": "FAIL",
        "started_at": started_at,
        "finished_at": "",
        "device_serial": "",
        "avd_name": "",
        "adb_path": adb_path or "",
        "emulator_path": emulator_path or "",
        "e2e_passed": False,
        "e2e_command": "",
        "gfxinfo": parse_gfxinfo(""),
        "jank_percent_threshold": float(cfg.get("jank_percent_threshold", 15.0)),
        "p95_ms_threshold": float(cfg.get("p95_ms_threshold", 24.0)),
        "logcat_errors": [],
        "logcat_error_count": 0,
        "screenshot_path": "",
        "abi_list": "",
        "release_apk_status": "SKIPPED_NO_APK",
        "release_apk_cold_start_ms": None,
        "emulator_stopped": False,
        "warnings": [],
        "errors": [],
    }

    emu_proc: subprocess.Popen[str] | None = None
    started_by_us = False
    serial = str(cfg.get("device_serial", "")).strip()

    try:
        if not adb_path:
            raise RuntimeError("Could not locate adb executable (PATH / ANDROID_HOME / LOCALAPPDATA).")

        online = _list_online_devices(adb_path)
        if serial and serial in online:
            result["device_serial"] = serial
        elif online and not serial:
            serial = online[0]
            result["device_serial"] = serial
        else:
            if not emulator_path:
                raise RuntimeError("No online Android device and emulator executable not found.")
            avd_name = str(cfg.get("avd_name", "")).strip()
            if not avd_name:
                avds = _list_avds(emulator_path)
                if not avds:
                    raise RuntimeError("No Android Virtual Devices (AVD) found via `emulator -list-avds`.")
                avd_name = avds[0]
            result["avd_name"] = avd_name
            before = set(online)
            emu_args = [str(a) for a in cfg.get("emulator_args", ["-no-boot-anim", "-no-audio", "-gpu", "auto"])]
            emu_cmd = [emulator_path, "-avd", avd_name, *emu_args]
            emu_proc = subprocess.Popen(
                emu_cmd,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                text=True,
            )
            started_by_us = True

            # Discover assigned serial for launched emulator.
            discover_deadline = time.monotonic() + 90
            while time.monotonic() < discover_deadline:
                if emu_proc.poll() is not None:
                    raise RuntimeError(f"Emulator exited unexpectedly with code {emu_proc.returncode}.")
                current = set(_list_online_devices(adb_path))
                new_devs = sorted(current - before)
                if serial and serial in current:
                    break
                if new_devs:
                    serial = new_devs[0]
                    break
                time.sleep(2.0)

            if not serial:
                raise RuntimeError("Timed out waiting for launched emulator to appear in `adb devices`.")
            result["device_serial"] = serial

            if not _wait_for_boot(adb_path, serial, timeout_s=180):
                raise RuntimeError(f"Timed out waiting for sys.boot_completed=1 on {serial}.")

        # Unlock keyguard cleanly.
        _run_cmd([adb_path, "-s", serial, "shell", "wm", "dismiss-keyguard"], timeout=15)

        # Read ABI list for ARM64 release APK compatibility check.
        abi_res = _run_cmd(
            [adb_path, "-s", serial, "shell", "getprop", "ro.product.cpu.abilist"],
            timeout=15,
        )
        abi_list = abi_res.stdout.strip()
        result["abi_list"] = abi_list

        # Clear gfxinfo & logcat before running E2E test.
        _run_cmd([adb_path, "-s", serial, "shell", "dumpsys", "gfxinfo", PACKAGE_NAME, "reset"], timeout=20)
        _run_cmd([adb_path, "-s", serial, "logcat", "-c"], timeout=15)

        if not flutter_path:
            raise RuntimeError("flutter executable not found (configure android.flutter_path or add to PATH).")

        xaut_app_dir = repo_root / "xaut_app"
        e2e_cmd = [
            flutter_path,
            "test",
            "integration_test/pre_release_e2e_test.dart",
            "-d",
            serial,
        ]
        if (xaut_app_dir / ".dart_tool" / "package_config.json").is_file():
            e2e_cmd.append("--no-pub")

        result["e2e_command"] = " ".join(e2e_cmd)
        e2e_passed, _e2e_rc, e2e_timed_out, e2e_err = run_e2e_with_timeout(
            e2e_cmd,
            cwd=xaut_app_dir,
            android_dir=android_dir,
            timeout_s=DEFAULT_E2E_TIMEOUT_SECONDS,
        )
        result["e2e_passed"] = e2e_passed
        result["e2e_timed_out"] = e2e_timed_out
        if e2e_err:
            result["errors"].append(e2e_err)

        # Always collect GPU metrics, screenshot, and logcat errors even after E2E timeout
        # so startup crashes (e.g. missing native ABI libflutter.so) are surfaced immediately.
        try:
            gfx_res = _run_cmd([adb_path, "-s", serial, "shell", "dumpsys", "gfxinfo", PACKAGE_NAME], timeout=20)
            (android_dir / "gfxinfo_raw.txt").write_text(gfx_res.stdout, encoding="utf-8")
            result["gfxinfo"] = parse_gfxinfo(gfx_res.stdout)
        except Exception as exc:  # noqa: BLE001
            result["warnings"].append(f"Failed to collect gfxinfo: {exc}")

        try:
            if not e2e_timed_out:
                fallback_debug_apk = (
                    repo_root
                    / "xaut_app"
                    / "build"
                    / "app"
                    / "outputs"
                    / "flutter-apk"
                    / "app-debug.apk"
                )
                main_debug_apk = build_main_debug_apk(flutter_path, xaut_app_dir)
                if main_debug_apk is None:
                    result["warnings"].append(
                        "Failed to rebuild debug APK with lib/main.dart entry; falling back to existing APK."
                    )
                if capture_live_app_screenshot(
                    adb_path,
                    serial,
                    screenshot_path,
                    wait_seconds=5.0,
                    fallback_apk_path=main_debug_apk or fallback_debug_apk,
                    force_install=bool(main_debug_apk),
                ):
                    result["screenshot_path"] = str(screenshot_path)
        except Exception as exc:  # noqa: BLE001
            result["warnings"].append(f"Failed to capture screenshot: {exc}")

        try:
            log_res = _run_cmd([adb_path, "-s", serial, "logcat", "-d", "*:E"], timeout=25)
            (android_dir / "logcat_errors_raw.txt").write_text(log_res.stdout, encoding="utf-8")
            err_lines = filter_logcat_errors(log_res.stdout)
            result["logcat_errors"] = err_lines
            result["logcat_error_count"] = len(err_lines)
            if err_lines:
                result["errors"].append(f"Detected {len(err_lines)} critical logcat error line(s).")
        except Exception as exc:  # noqa: BLE001
            result["warnings"].append(f"Failed to collect logcat: {exc}")

        # Optional release APK install & cold start timing.
        resolved_apk = apk_path.strip()
        if not resolved_apk and pr_number.strip():
            downloaded = _download_pr_apk(pr_number.strip(), report_dir / "downloads")
            if downloaded:
                resolved_apk = downloaded

        if resolved_apk:
            if not Path(resolved_apk).is_file():
                result["release_apk_status"] = "FAIL_APK_NOT_FOUND"
                result["errors"].append(f"Release APK not found: {resolved_apk}")
            elif not check_arm64_abi_support(abi_list):
                result["release_apk_status"] = "SKIPPED_ABI_MISMATCH"
            else:
                inst = _run_cmd([adb_path, "-s", serial, "install", "-r", resolved_apk], timeout=120)
                if inst.returncode != 0:
                    result["release_apk_status"] = "FAIL_INSTALL"
                    result["errors"].append(f"Release APK install failed: {inst.stderr.strip() or inst.stdout.strip()}")
                else:
                    start_res = _run_cmd(
                        [adb_path, "-s", serial, "shell", "am", "start", "-W", "-n", MAIN_ACTIVITY],
                        timeout=60,
                    )
                    total_ms = parse_am_start_total_time_ms(start_res.stdout)
                    result["release_apk_cold_start_ms"] = total_ms
                    result["release_apk_status"] = "PASS" if start_res.returncode == 0 else "FAIL_START"
                    if start_res.returncode != 0:
                        result["errors"].append("Release APK cold start via `am start -W` failed.")
                    else:
                        release_shot = android_dir / "release_apk_screen.png"
                        if capture_live_app_screenshot(adb_path, serial, release_shot, wait_seconds=3.0):
                            result["release_apk_screenshot_path"] = str(release_shot)

        # Threshold checks (non-fatal warnings; keep errors strictly for failures/crashes).
        gfx = result["gfxinfo"]
        if gfx.get("parsed") and gfx.get("total_frames", 0) > 0:
            if float(gfx["jank_percent"]) > result["jank_percent_threshold"]:
                result["warnings"].append(
                    f"Janky frames {gfx['jank_percent']}% exceeds threshold {result['jank_percent_threshold']}%."
                )
            if float(gfx["p95_ms"]) > result["p95_ms_threshold"]:
                result["warnings"].append(
                    f"P95 frame time {gfx['p95_ms']}ms exceeds threshold {result['p95_ms_threshold']}ms."
                )

        if not result["errors"] and result["e2e_passed"]:
            result["status"] = "WARN" if result["warnings"] else "PASS"
    except Exception as exc:  # noqa: BLE001 - top-level runner records failure JSON
        result["errors"].append(str(exc))
        result["status"] = "FAIL"
    finally:
        if started_by_us and serial and adb_path and bool(cfg.get("stop_emulator_after_run", True)):
            result["emulator_stopped"] = _stop_emulator_and_wait(adb_path, serial, timeout_s=60)
        if emu_proc is not None and emu_proc.poll() is None and started_by_us and bool(cfg.get("stop_emulator_after_run", True)):
            emu_proc.terminate()
            try:
                emu_proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                emu_proc.kill()

        result["finished_at"] = datetime.now(timezone.utc).isoformat()
        result_path.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")

    return result


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run Android AVD E2E & GPU perf QA.")
    parser.add_argument("--config", default="scripts/qa/qa_local.json", help="Path to local QA config JSON.")
    parser.add_argument("--report-dir", default="qa_reports/latest", help="Output report directory.")
    parser.add_argument("--apk", default="", help="Optional local ARM64 APK path.")
    parser.add_argument("--pr", default="", help="Optional PR number to download CI APK artifact.")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parents[2]
    res = run_android_qa(
        repo_root=repo_root,
        config_path=Path(args.config),
        report_dir=Path(args.report_dir),
        apk_path=args.apk,
        pr_number=args.pr,
    )
    print(f"Android QA status: {res['status']}")
    return 0 if res["status"] in ("PASS", "WARN") else 1


if __name__ == "__main__":
    sys.exit(main())
