#!/usr/bin/env python3
"""One-click serial promo screenshot & poster pipeline.

Reuses scripts/qa/qa_local.json and executes strictly serially (16 GB RAM safe):
  Stage 1: Boot Android AVD -> `flutter drive` -> kill emulator
  Stage 2: Boot clean Win11 VMware VM -> crop desktop window -> soft stop VM
  Stage 3: Synthesize 6 README banners & campus share poster into <out>/final/

Standard-library only. Compatible with Windows and Linux.
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
from typing import Any

PROMO_DIR = Path(__file__).resolve().parent
QA_DIR = PROMO_DIR.parent / "qa"
for _p in (str(PROMO_DIR), str(QA_DIR)):
    if _p not in sys.path:
        sys.path.insert(0, _p)

from render_promo_assets import render_all_promo_assets  # noqa: E402
from run_android_qa import (  # noqa: E402
    _list_avds,
    _list_online_devices,
    _load_android_config,
    _run_cmd,
    _stop_emulator_and_wait,
    _wait_for_boot,
    detect_android_tool,
    resolve_flutter_path,
)

DEFAULT_DRIVE_TIMEOUT_SECONDS = 900


def build_android_drive_cmd(
    flutter_path: str,
    serial: str,
    *,
    include_no_pub: bool = True,
) -> list[str]:
    """Build the `flutter drive` command for Android promo screenshot capture."""
    cmd = [
        flutter_path,
        "drive",
        "--driver=test_driver/promo_driver.dart",
        "--target=integration_test/promo_screenshot_capture_test.dart",
        "-d",
        serial,
    ]
    if include_no_pub:
        cmd.append("--no-pub")
    return cmd


def run_android_promo_capture(
    *,
    repo_root: Path,
    config_path: Path,
    raw_dir: Path,
) -> bool:
    """Boot AVD (if needed), capture 6 Android screenshots, and kill emulator."""
    raw_dir.mkdir(parents=True, exist_ok=True)
    cfg = _load_android_config(config_path)
    adb_path = detect_android_tool("adb", str(cfg.get("adb_path", "")))
    emulator_path = detect_android_tool("emulator", str(cfg.get("emulator_path", "")))
    flutter_path = resolve_flutter_path(str(cfg.get("flutter_path", "")))

    if not adb_path:
        raise RuntimeError("Could not locate adb executable.")
    if not flutter_path:
        raise RuntimeError("Could not locate flutter executable.")

    emu_proc: subprocess.Popen[str] | None = None
    started_by_us = False
    serial = str(cfg.get("device_serial", "")).strip()

    try:
        online = _list_online_devices(adb_path)
        if serial and serial in online:
            pass
        elif online and not serial:
            serial = online[0]
        else:
            if not emulator_path:
                raise RuntimeError("No online Android device and emulator executable not found.")
            avd_name = str(cfg.get("avd_name", "")).strip()
            if not avd_name:
                avds = _list_avds(emulator_path)
                if not avds:
                    raise RuntimeError("No Android Virtual Devices (AVD) found.")
                avd_name = avds[0]
            before = set(online)
            emu_args = [
                str(a)
                for a in cfg.get("emulator_args", ["-no-boot-anim", "-no-audio", "-gpu", "auto"])
            ]
            emu_proc = subprocess.Popen(
                [emulator_path, "-avd", avd_name, *emu_args],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                text=True,
            )
            started_by_us = True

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
                raise RuntimeError("Timed out waiting for launched emulator in `adb devices`.")
            if not _wait_for_boot(adb_path, serial, timeout_s=180):
                raise RuntimeError(f"Timed out waiting for boot completion on {serial}.")

        _run_cmd([adb_path, "-s", serial, "shell", "wm", "dismiss-keyguard"], timeout=15)

        xaut_app_dir = repo_root / "xaut_app"
        include_no_pub = (xaut_app_dir / ".dart_tool" / "package_config.json").is_file()
        drive_cmd = build_android_drive_cmd(
            flutter_path,
            serial,
            include_no_pub=include_no_pub,
        )

        env = dict(os.environ)
        env["PROMO_OUT_DIR"] = str(raw_dir.resolve())
        proc = subprocess.run(
            drive_cmd,
            cwd=str(xaut_app_dir),
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=DEFAULT_DRIVE_TIMEOUT_SECONDS,
            check=False,
        )
        (raw_dir / "android_drive_stdout.log").write_text(proc.stdout, encoding="utf-8")
        (raw_dir / "android_drive_stderr.log").write_text(proc.stderr, encoding="utf-8")
        if proc.returncode != 0:
            raise RuntimeError(f"flutter drive failed with exit code {proc.returncode}.")
        return True
    finally:
        if started_by_us and serial and adb_path and bool(cfg.get("stop_emulator_after_run", True)):
            _stop_emulator_and_wait(adb_path, serial, timeout_s=60)
        if (
            emu_proc is not None
            and emu_proc.poll() is None
            and started_by_us
            and bool(cfg.get("stop_emulator_after_run", True))
        ):
            emu_proc.terminate()
            try:
                emu_proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                emu_proc.kill()


def build_windows_capture_cmd(
    *,
    ps_script: Path,
    config_path: Path,
    raw_dir: Path,
    zip_path: str = "",
    release_tag: str = "v3.1.0",
    pr_number: str = "",
    snapshot_name: str = "",
) -> list[str]:
    """Build the PowerShell command invoking capture_windows_promo.ps1."""
    cmd = [
        "powershell.exe",
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        str(ps_script),
        "-ConfigPath",
        str(config_path),
        "-OutDir",
        str(raw_dir),
    ]
    if zip_path:
        cmd.extend(["-ZipPath", zip_path])
    if release_tag:
        cmd.extend(["-ReleaseTag", release_tag])
    if pr_number:
        cmd.extend(["-PrNumber", pr_number])
    if snapshot_name:
        cmd.extend(["-SnapshotName", snapshot_name])
    return cmd


def run_windows_promo_capture(
    *,
    repo_root: Path,
    config_path: Path,
    raw_dir: Path,
    zip_path: str = "",
    release_tag: str = "v3.1.0",
    pr_number: str = "",
    snapshot_name: str = "",
) -> bool:
    """Capture Windows desktop screenshot inside clean Win11 VMware snapshot."""
    raw_dir.mkdir(parents=True, exist_ok=True)
    ps_script = repo_root / "scripts" / "promo" / "capture_windows_promo.ps1"
    cmd = build_windows_capture_cmd(
        ps_script=ps_script,
        config_path=config_path,
        raw_dir=raw_dir,
        zip_path=zip_path,
        release_tag=release_tag,
        pr_number=pr_number,
        snapshot_name=snapshot_name,
    )
    proc = subprocess.run(
        cmd,
        cwd=str(repo_root),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=600,
        check=False,
    )
    (raw_dir / "windows_promo_stdout.log").write_text(proc.stdout, encoding="utf-8")
    (raw_dir / "windows_promo_stderr.log").write_text(proc.stderr, encoding="utf-8")
    if proc.returncode != 0:
        raise RuntimeError(f"capture_windows_promo.ps1 exited with code {proc.returncode}.")
    return True


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Run full promo screenshot & poster pipeline.")
    parser.add_argument("--config", default="scripts/qa/qa_local.json", help="Shared QA config JSON.")
    parser.add_argument("--out-dir", default="", help="Output base directory (default: qa_reports/promo_out/<timestamp>).")
    parser.add_argument("--skip-android", action="store_true", help="Skip Android AVD screenshot capture.")
    parser.add_argument("--skip-windows", action="store_true", help="Skip Windows VMware screenshot capture.")
    parser.add_argument(
        "--render-only",
        dest="render_only",
        default="",
        help="Skip captures and render assets directly from the given raw screenshot directory.",
    )
    parser.add_argument("--zip", dest="zip_path", default="", help="Optional local Windows ZIP bundle path.")
    parser.add_argument("--release-tag", default="v3.1.0", help="Release tag to fetch Windows ZIP from.")
    parser.add_argument("--pr", default="", help="Optional PR number for CI Windows artifact download.")
    parser.add_argument("--snapshot", default="", help="Override VMware snapshot name.")
    parser.add_argument("--browser", default="", help="Explicit path to Edge/Chrome/Chromium executable.")
    parser.add_argument("--keep-html", action="store_true", help="Keep rendered HTML files for tuning.")
    parser.add_argument("--strict", action="store_true", help="Fail rendering if any raw screenshot is missing.")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None, *, deps: dict[str, Any] | None = None) -> int:
    args = parse_args(argv)
    repo_root = Path(__file__).resolve().parents[2]
    config_path = Path(args.config)
    if not config_path.is_absolute():
        config_path = repo_root / config_path

    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    out_dir = Path(args.out_dir) if args.out_dir else (repo_root / "qa_reports" / "promo_out" / timestamp)
    if not out_dir.is_absolute():
        out_dir = repo_root / out_dir

    if args.render_only:
        raw_dir = Path(args.render_only)
        if not raw_dir.is_absolute():
            raw_dir = repo_root / raw_dir
        skip_android = True
        skip_windows = True
    else:
        raw_dir = out_dir / "raw"
        skip_android = bool(args.skip_android)
        skip_windows = bool(args.skip_windows)

    d = deps or {}
    android_fn = d.get("android", run_android_promo_capture)
    windows_fn = d.get("windows", run_windows_promo_capture)
    render_fn = d.get("render", render_all_promo_assets)

    if not skip_android:
        print("=== Stage 1: Android AVD Promo Screenshot Capture ===")
        android_fn(repo_root=repo_root, config_path=config_path, raw_dir=raw_dir)
        print("Stage 1 completed.")

    if not skip_windows:
        print("=== Stage 2: Windows Win11 VM Promo Screenshot Capture ===")
        windows_fn(
            repo_root=repo_root,
            config_path=config_path,
            raw_dir=raw_dir,
            zip_path=args.zip_path,
            release_tag=args.release_tag,
            pr_number=args.pr,
            snapshot_name=args.snapshot,
        )
        print("Stage 2 completed.")

    print("=== Stage 3: Synthesize Promo Banners & Campus Poster ===")
    logo_path = repo_root / "xaut_app" / "assets" / "logo.png"
    written = render_fn(
        raw_dir=raw_dir,
        out_dir=out_dir,
        logo_path=logo_path,
        browser_path=args.browser,
        keep_html=args.keep_html,
        strict=args.strict,
    )
    print(f"Stage 3 completed: {len(written)} asset(s) written to {out_dir / 'final'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
