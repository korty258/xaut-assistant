#!/usr/bin/env python3
"""Serial pre-release QA orchestrator & Markdown report generator.

Strictly serial execution to protect 15.7 GB host RAM:
  Stage 1: Android Studio AVD QA (kills emulator before continuing)
  Stage 2: VMware Win11 clean snapshot QA (soft stops VM on exit)
  Stage 3: Generate <ReportDir>/QA_REPORT.md

Standard-library only. Compatible with Windows and Linux.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from run_android_qa import run_android_qa  # noqa: E402


def evaluate_android_verdict(
    result: dict[str, Any] | None,
    *,
    skipped: bool = False,
) -> str:
    """Return PASS / WARN / FAIL for the Android QA stage."""
    if skipped or result is None:
        return "SKIPPED"
    if not result.get("e2e_passed", False):
        return "FAIL"
    if int(result.get("logcat_error_count", 0)) > 0:
        return "FAIL"
    if str(result.get("release_apk_status", "")).startswith("FAIL"):
        return "FAIL"

    gfx = result.get("gfxinfo") or {}
    jank_thr = float(result.get("jank_percent_threshold", 15.0))
    p95_thr = float(result.get("p95_ms_threshold", 24.0))
    if gfx.get("parsed") and int(gfx.get("total_frames", 0)) > 0:
        if float(gfx.get("jank_percent", 0.0)) > jank_thr:
            return "WARN"
        if float(gfx.get("p95_ms", 0.0)) > p95_thr:
            return "WARN"

    if result.get("errors"):
        return "FAIL"
    if result.get("warnings"):
        return "WARN"
    return "PASS"


def evaluate_windows_verdict(
    result: dict[str, Any] | None,
    *,
    cold_start_ms_threshold: int = 8000,
    skipped: bool = False,
) -> str:
    """Return PASS / WARN / FAIL for the Windows VMware QA stage."""
    if skipped or result is None:
        return "SKIPPED"
    if str(result.get("status", "FAIL")).upper() != "PASS":
        return "FAIL"
    if not result.get("exe_exists", False):
        return "FAIL"
    if not result.get("forbidden_exe_absent", False):
        return "FAIL"
    if not result.get("single_instance_ok", False):
        return "FAIL"
    if int(result.get("crash_event_count", 0)) > 0:
        return "FAIL"
    cold_ms = int(result.get("cold_start_ms", -1))
    if cold_ms < 0:
        return "FAIL"
    if cold_ms > cold_start_ms_threshold:
        return "WARN"
    return "PASS"


def compute_overall_verdict(android_verdict: str, windows_verdict: str) -> str:
    """Aggregate stage verdicts into overall PASS / WARN / FAIL."""
    active = [v for v in (android_verdict, windows_verdict) if v != "SKIPPED"]
    if not active:
        return "WARN"
    if "FAIL" in active:
        return "FAIL"
    if "WARN" in active:
        return "WARN"
    return "PASS"


def render_markdown_report(
    *,
    run_id: str,
    android_result: dict[str, Any] | None,
    windows_result: dict[str, Any] | None,
    android_skipped: bool,
    windows_skipped: bool,
    cold_start_ms_threshold: int = 8000,
) -> str:
    """Render standardized QA_REPORT.md content."""
    android_v = evaluate_android_verdict(android_result, skipped=android_skipped)
    windows_v = evaluate_windows_verdict(
        windows_result,
        cold_start_ms_threshold=cold_start_ms_threshold,
        skipped=windows_skipped,
    )
    overall = compute_overall_verdict(android_v, windows_v)

    lines: list[str] = [
        f"# 金花助手发版前全自动 QA 验收报告 ({run_id})",
        "",
        f"- **总判定**：`{overall}`",
        f"- **Android AVD 阶段**：`{android_v}`",
        f"- **Windows 纯净 VM 阶段**：`{windows_v}`",
        f"- **生成时间 (UTC)**：{datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M:%S')}",
        "",
        "## 一、核心指标总览",
        "",
        "| 维度 | 指标 | 实测值 | 阈值 / 要求 | 结论 |",
        "| --- | --- | --- | --- | --- |",
    ]

    if android_skipped or android_result is None:
        lines.append("| Android | 全部检查 | SKIPPED | - | `SKIPPED` |")
    else:
        gfx = android_result.get("gfxinfo") or {}
        has_gfx_frames = bool(gfx.get("parsed")) and int(gfx.get("total_frames", 0)) > 0
        jank_thr = android_result.get("jank_percent_threshold", 15.0)
        p95_thr = android_result.get("p95_ms_threshold", 24.0)
        jank_verdict = (
            ("PASS" if float(gfx.get("jank_percent", 0.0)) <= float(jank_thr) else "WARN")
            if has_gfx_frames
            else "N/A"
        )
        p95_verdict = (
            ("PASS" if float(gfx.get("p95_ms", 0.0)) <= float(p95_thr) else "WARN")
            if has_gfx_frames
            else "N/A"
        )
        lines.append(
            f"| Android | E2E 5 场景集成测试 | {'PASS' if android_result.get('e2e_passed') else 'FAIL'} | 全绿 | `{'PASS' if android_result.get('e2e_passed') else 'FAIL'}` |"
        )
        lines.append(
            f"| Android | 总渲染帧 / Janky frames | {gfx.get('total_frames', 0)} / {gfx.get('janky_frames', 0)} ({gfx.get('jank_percent', 0.0)}%) | <= {jank_thr}% | `{jank_verdict}` |"
        )
        lines.append(
            f"| Android | 帧耗时 P50 / P90 / P95 / P99 (ms) | {gfx.get('p50_ms', 0.0)} / {gfx.get('p90_ms', 0.0)} / {gfx.get('p95_ms', 0.0)} / {gfx.get('p99_ms', 0.0)} | P95 <= {p95_thr}ms | `{p95_verdict}` |"
        )
        err_cnt = int(android_result.get("logcat_error_count", 0))
        lines.append(
            f"| Android | Logcat 关键异常数 | {err_cnt} | 0 | `{'PASS' if err_cnt == 0 else 'FAIL'}` |"
        )
        lines.append(
            f"| Android | ARM64 Release APK 装测 | {android_result.get('release_apk_status', 'SKIPPED_NO_APK')} (ABI: {android_result.get('abi_list') or 'N/A'}) | 兼容时冷启成功 | `{android_result.get('release_apk_status', 'SKIPPED_NO_APK')}` |"
        )

    if windows_skipped or windows_result is None:
        lines.append("| Windows | 全部检查 | SKIPPED | - | `SKIPPED` |")
    else:
        cold_ms = int(windows_result.get("cold_start_ms", -1))
        cold_ok = 0 <= cold_ms <= cold_start_ms_threshold
        lines.append(
            f"| Windows | 产物合规 (`jinhua_assistant.exe` / 无旧包 / VC++ DLL) | exe={windows_result.get('exe_exists')}, noLegacy={windows_result.get('forbidden_exe_absent')}, vc={windows_result.get('vcruntime_exists')}, msvcp={windows_result.get('msvcp_exists')} | 全 true | `{'PASS' if (windows_result.get('exe_exists') and windows_result.get('forbidden_exe_absent') and windows_result.get('vcruntime_exists') and windows_result.get('msvcp_exists')) else 'FAIL'}` |"
        )
        lines.append(
            f"| Windows | 冷启动耗时 (ms) | {cold_ms} | <= {cold_start_ms_threshold} ms | `{'PASS' if cold_ok else ('FAIL' if cold_ms < 0 else 'WARN')}` |"
        )
        lines.append(
            f"| Windows | 单实例互斥锁 | ok={windows_result.get('single_instance_ok')} (secondExit={windows_result.get('second_exit_code')}, alive={windows_result.get('alive_process_count')}) | ok=true | `{'PASS' if windows_result.get('single_instance_ok') else 'FAIL'}` |"
        )
        lines.append(
            f"| Windows | WebView2 / vcruntime140 版本 | {windows_result.get('webview2_version', 'UNKNOWN')} / {windows_result.get('vcruntime_version', 'UNKNOWN')} | 记录留证 | `INFO` |"
        )
        crash_cnt = int(windows_result.get("crash_event_count", 0))
        lines.append(
            f"| Windows | Application 事件日志崩溃数 | {crash_cnt} | 0 | `{'PASS' if crash_cnt == 0 else 'FAIL'}` |"
        )

    lines.extend(["", "## 二、截图清单", ""])
    screenshots: list[str] = []
    if android_result and android_result.get("screenshot_path"):
        screenshots.append(f"- Android: `{android_result['screenshot_path']}`")
    if windows_result:
        win_shot = windows_result.get("screenshot") or "windows/app_screen.png"
        screenshots.append(f"- Windows: `{win_shot}`")
    if screenshots:
        lines.extend(screenshots)
    else:
        lines.append("- 无截图文件")

    lines.extend(["", "## 三、错误与日志摘要", ""])
    all_items: list[str] = []
    if android_result:
        for w in android_result.get("warnings", []):
            all_items.append(f"- [Android][WARN] {w}")
        for e in android_result.get("errors", []):
            all_items.append(f"- [Android][ERROR] {e}")
        for log_line in android_result.get("logcat_errors", [])[:15]:
            all_items.append(f"  - Logcat: `{log_line}`")
    if windows_result:
        for e in windows_result.get("errors", []):
            all_items.append(f"- [Windows][ERROR] {e}")
        for ev in windows_result.get("crash_events", [])[:10]:
            all_items.append(
                f"  - EventLog ({ev.get('provider')} #{ev.get('event_id')}): `{ev.get('message', '')}`"
            )
    if all_items:
        lines.extend(all_items)
    else:
        lines.append("- 零异常、零告警、零崩溃。")

    lines.append("")
    return "\n".join(lines)


def _load_cold_start_threshold(config_path: Path) -> int:
    if not config_path.is_file():
        return 8000
    try:
        raw = json.loads(config_path.read_text(encoding="utf-8"))
        return int(raw.get("vmware", {}).get("cold_start_ms_threshold", 8000))
    except (OSError, ValueError, json.JSONDecodeError, AttributeError):
        return 8000


def _run_windows_qa(
    *,
    repo_root: Path,
    config_path: Path,
    report_dir: Path,
    zip_path: str,
    pr_number: str,
    snapshot_name: str,
) -> dict[str, Any]:
    ps_script = repo_root / "scripts" / "qa" / "run_vmware_qa.ps1"
    cmd = [
        "powershell.exe",
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        str(ps_script),
        "-ConfigPath",
        str(config_path),
        "-ReportDir",
        str(report_dir),
    ]
    if zip_path:
        cmd.extend(["-ZipPath", zip_path])
    if pr_number:
        cmd.extend(["-PrNumber", pr_number])
    if snapshot_name:
        cmd.extend(["-SnapshotName", snapshot_name])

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
    win_dir = report_dir / "windows"
    win_dir.mkdir(parents=True, exist_ok=True)
    (win_dir / "orchestrator_stdout.log").write_text(proc.stdout, encoding="utf-8")
    (win_dir / "orchestrator_stderr.log").write_text(proc.stderr, encoding="utf-8")

    result_path = win_dir / "windows_result.json"
    if result_path.is_file():
        return json.loads(result_path.read_text(encoding="utf-8"))
    return {
        "status": "FAIL",
        "errors": [f"run_vmware_qa.ps1 exited with {proc.returncode} and produced no windows_result.json."],
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run serial pre-release QA suite.")
    parser.add_argument("--config", default="scripts/qa/qa_local.json", help="Path to local QA config JSON.")
    parser.add_argument("--report-dir", default="", help="Output directory (defaults to qa_reports/<run_id>).")
    parser.add_argument("--skip-android", action="store_true", help="Skip Android AVD stage.")
    parser.add_argument("--skip-windows", action="store_true", help="Skip Windows VMware stage.")
    parser.add_argument("--pr", default="", help="Optional PR number for CI artifact download.")
    parser.add_argument("--zip", dest="zip_path", default="", help="Optional local Windows ZIP path.")
    parser.add_argument("--apk", dest="apk_path", default="", help="Optional local Android ARM64 APK path.")
    parser.add_argument("--snapshot", default="", help="Override VMware snapshot name.")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parents[2]
    config_path = Path(args.config)
    if not config_path.is_absolute():
        config_path = repo_root / config_path

    run_id = datetime.now().strftime("%Y%m%d_%H%M%S")
    report_dir = Path(args.report_dir) if args.report_dir else (repo_root / "qa_reports" / run_id)
    report_dir.mkdir(parents=True, exist_ok=True)

    cold_start_thr = _load_cold_start_threshold(config_path)

    # Strict serial execution: Stage 1 Android -> kill emulator -> Stage 2 Windows VM.
    android_result: dict[str, Any] | None = None
    if not args.skip_android:
        print("=== Stage 1: Android AVD QA ===")
        android_result = run_android_qa(
            repo_root=repo_root,
            config_path=config_path,
            report_dir=report_dir,
            apk_path=args.apk_path,
            pr_number=args.pr,
        )
        print(f"Stage 1 finished: {android_result.get('status')}")

    windows_result: dict[str, Any] | None = None
    if not args.skip_windows:
        print("=== Stage 2: Windows VMware Clean Snapshot QA ===")
        windows_result = _run_windows_qa(
            repo_root=repo_root,
            config_path=config_path,
            report_dir=report_dir,
            zip_path=args.zip_path,
            pr_number=args.pr,
            snapshot_name=args.snapshot,
        )
        print(f"Stage 2 finished: {windows_result.get('status')}")

    # Stage 3: Generate Markdown report.
    report_md = render_markdown_report(
        run_id=run_id,
        android_result=android_result,
        windows_result=windows_result,
        android_skipped=args.skip_android,
        windows_skipped=args.skip_windows,
        cold_start_ms_threshold=cold_start_thr,
    )
    report_path = report_dir / "QA_REPORT.md"
    report_path.write_text(report_md, encoding="utf-8")
    print(f"Report written to: {report_path}")

    overall = compute_overall_verdict(
        evaluate_android_verdict(android_result, skipped=args.skip_android),
        evaluate_windows_verdict(
            windows_result,
            cold_start_ms_threshold=cold_start_thr,
            skipped=args.skip_windows,
        ),
    )
    return 0 if overall in ("PASS", "WARN") else 1


if __name__ == "__main__":
    sys.exit(main())
