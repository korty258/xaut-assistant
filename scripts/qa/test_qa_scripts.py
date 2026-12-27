#!/usr/bin/env python3
"""Unit tests for pre-release QA automation parsers & report renderer."""

from __future__ import annotations

import inspect
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

QA_DIR = Path(__file__).resolve().parent
if str(QA_DIR) not in sys.path:
    sys.path.insert(0, str(QA_DIR))

import run_android_qa  # noqa: E402
from run_android_qa import (  # noqa: E402
    build_main_debug_apk,
    check_arm64_abi_support,
    filter_logcat_errors,
    parse_am_start_total_time_ms,
    parse_gfxinfo,
    resolve_flutter_path,
    run_e2e_with_timeout,
    capture_live_app_screenshot,
)
from run_pre_release_qa import (  # noqa: E402
    compute_overall_verdict,
    evaluate_android_verdict,
    evaluate_windows_verdict,
    render_markdown_report,
)


class TestGfxInfoParsing(unittest.TestCase):
    def test_parse_typical_gfxinfo(self) -> None:
        sample = """
Applications Graphics Acceleration Info:
Stats since: 1234567890ns
Total frames rendered: 420
Janky frames: 21 (5.00%)
Janky frames (legacy): 18 (4.29%)
50th percentile: 9ms
90th percentile: 14ms
95th percentile: 17.5ms
99th percentile: 26ms
"""
        parsed = parse_gfxinfo(sample)
        self.assertTrue(parsed["parsed"])
        self.assertEqual(parsed["total_frames"], 420)
        self.assertEqual(parsed["janky_frames"], 21)
        self.assertAlmostEqual(parsed["jank_percent"], 5.0)
        self.assertAlmostEqual(parsed["p50_ms"], 9.0)
        self.assertAlmostEqual(parsed["p90_ms"], 14.0)
        self.assertAlmostEqual(parsed["p95_ms"], 17.5)
        self.assertAlmostEqual(parsed["p99_ms"], 26.0)

    def test_parse_empty_gfxinfo(self) -> None:
        parsed = parse_gfxinfo("")
        self.assertFalse(parsed["parsed"])
        self.assertEqual(parsed["total_frames"], 0)
        self.assertEqual(parsed["jank_percent"], 0.0)


class TestLogcatFiltering(unittest.TestCase):
    def test_filters_critical_errors_only(self) -> None:
        raw = "\n".join(
            [
                "12-26 21:00:00.000  123  456 E Tag: benign diagnostic message",
                "12-26 21:00:01.000  123  456 E AndroidRuntime: FATAL EXCEPTION: main",
                "12-26 21:00:02.000  123  456 E flutter : FlutterError: RenderFlex overflowed",
                "12-26 21:00:03.000  123  456 E flutter : Unhandled Exception: StateError",
                "12-26 21:00:04.000  123  456 E Camera: ignored warning",
            ]
        )
        hits = filter_logcat_errors(raw)
        self.assertEqual(len(hits), 3)
        self.assertIn("FATAL EXCEPTION", hits[0])
        self.assertIn("FlutterError", hits[1])
        self.assertIn("Unhandled Exception", hits[2])

    def test_empty_logcat(self) -> None:
        self.assertEqual(filter_logcat_errors(""), [])


class TestAbiAndStartTime(unittest.TestCase):
    def test_arm64_abi_detection(self) -> None:
        self.assertTrue(check_arm64_abi_support("arm64-v8a,armeabi-v7a,armeabi"))
        self.assertTrue(check_arm64_abi_support("x86_64,arm64-v8a"))
        self.assertFalse(check_arm64_abi_support("x86_64,x86"))
        self.assertFalse(check_arm64_abi_support(""))

    def test_parse_am_start_time(self) -> None:
        out = "Status: ok\nTotalTime: 1342\nWaitTime: 1350\nComplete\n"
        self.assertEqual(parse_am_start_total_time_ms(out), 1342)
        self.assertIsNone(parse_am_start_total_time_ms("Status: error"))


class TestVerdictAndReport(unittest.TestCase):
    def setUp(self) -> None:
        self.android_ok = {
            "status": "PASS",
            "e2e_passed": True,
            "gfxinfo": {
                "parsed": True,
                "total_frames": 300,
                "janky_frames": 12,
                "jank_percent": 4.0,
                "p50_ms": 8.0,
                "p90_ms": 13.0,
                "p95_ms": 16.0,
                "p99_ms": 22.0,
            },
            "jank_percent_threshold": 15.0,
            "p95_ms_threshold": 24.0,
            "logcat_error_count": 0,
            "logcat_errors": [],
            "release_apk_status": "SKIPPED_ABI_MISMATCH",
            "abi_list": "x86_64",
            "screenshot_path": "qa_reports/test/android/app_screen.png",
            "warnings": [],
            "errors": [],
        }
        self.windows_ok = {
            "status": "PASS",
            "exe_exists": True,
            "forbidden_exe_absent": True,
            "flutter_assets_exists": True,
            "vcruntime_exists": True,
            "msvcp_exists": True,
            "webview2_version": "132.0.2957.140",
            "vcruntime_version": "14.42.34433.0",
            "cold_start_ms": 2150,
            "single_instance_ok": True,
            "second_exit_code": 0,
            "alive_process_count": 1,
            "crash_event_count": 0,
            "crash_events": [],
            "errors": [],
        }

    def test_all_pass_verdict(self) -> None:
        av = evaluate_android_verdict(self.android_ok)
        wv = evaluate_windows_verdict(self.windows_ok, cold_start_ms_threshold=8000)
        self.assertEqual(av, "PASS")
        self.assertEqual(wv, "PASS")
        self.assertEqual(compute_overall_verdict(av, wv), "PASS")

    def test_android_thresholds_warn(self) -> None:
        high_jank = dict(self.android_ok)
        high_jank["gfxinfo"] = dict(self.android_ok["gfxinfo"], jank_percent=18.5)
        self.assertEqual(evaluate_android_verdict(high_jank), "WARN")

        high_p95 = dict(self.android_ok)
        high_p95["gfxinfo"] = dict(self.android_ok["gfxinfo"], p95_ms=29.0)
        self.assertEqual(evaluate_android_verdict(high_p95), "WARN")

        warn_only = dict(
            self.android_ok,
            status="WARN",
            warnings=["Janky frames 18.5% exceeds threshold 15.0%."],
            errors=[],
        )
        self.assertEqual(evaluate_android_verdict(warn_only), "WARN")
        self.assertEqual(compute_overall_verdict("WARN", "PASS"), "WARN")

        md_warn = render_markdown_report(
            run_id="20261226_223000",
            android_result=warn_only,
            windows_result=self.windows_ok,
            android_skipped=False,
            windows_skipped=False,
            cold_start_ms_threshold=8000,
        )
        self.assertIn("[Android][WARN] Janky frames 18.5% exceeds threshold 15.0%.", md_warn)
        self.assertIn("`WARN`", md_warn)

        with_error = dict(warn_only, status="FAIL", errors=["Logcat fatal error"])
        self.assertEqual(evaluate_android_verdict(with_error), "FAIL")

    def test_windows_thresholds_and_failures(self) -> None:
        slow = dict(self.windows_ok, cold_start_ms=9500)
        self.assertEqual(evaluate_windows_verdict(slow, cold_start_ms_threshold=8000), "WARN")

        legacy = dict(self.windows_ok, forbidden_exe_absent=False)
        self.assertEqual(evaluate_windows_verdict(legacy, cold_start_ms_threshold=8000), "FAIL")

        crashed = dict(self.windows_ok, crash_event_count=1)
        self.assertEqual(evaluate_windows_verdict(crashed, cold_start_ms_threshold=8000), "FAIL")

    def test_markdown_report_rendering(self) -> None:
        md = render_markdown_report(
            run_id="20261226_220000",
            android_result=self.android_ok,
            windows_result=self.windows_ok,
            android_skipped=False,
            windows_skipped=False,
            cold_start_ms_threshold=8000,
        )
        self.assertIn("`PASS`", md)
        self.assertIn("jinhua_assistant.exe", md)
        self.assertIn("132.0.2957.140", md)
        self.assertIn("SKIPPED_ABI_MISMATCH", md)
        self.assertIn("qa_reports/test/android/app_screen.png", md)
        self.assertNotIn("座位号", md)

    def test_markdown_report_marks_empty_gfxinfo_na(self) -> None:
        for parsed_flag in (False, True):
            empty_gfx_android = dict(
                self.android_ok,
                gfxinfo={
                    "parsed": parsed_flag,
                    "total_frames": 0,
                    "janky_frames": 0,
                    "jank_percent": 0.0,
                    "p50_ms": 0.0,
                    "p90_ms": 0.0,
                    "p95_ms": 0.0,
                    "p99_ms": 0.0,
                },
            )
            md = render_markdown_report(
                run_id="20261227_050000",
                android_result=empty_gfx_android,
                windows_result=self.windows_ok,
                android_skipped=False,
                windows_skipped=False,
                cold_start_ms_threshold=8000,
            )
            lines = md.splitlines()
            janky_line = next(line for line in lines if "总渲染帧 / Janky frames" in line)
            pct_line = next(line for line in lines if "帧耗时 P50 / P90 / P95 / P99 (ms)" in line)
            self.assertTrue(janky_line.endswith("| `N/A` |"), janky_line)
            self.assertTrue(pct_line.endswith("| `N/A` |"), pct_line)

    def test_skipped_overall(self) -> None:
        self.assertEqual(compute_overall_verdict("SKIPPED", "PASS"), "PASS")
        self.assertEqual(compute_overall_verdict("SKIPPED", "FAIL"), "FAIL")
        self.assertEqual(compute_overall_verdict("SKIPPED", "SKIPPED"), "WARN")


class TestFlutterPathAndTimeoutLogs(unittest.TestCase):
    def test_resolve_flutter_path_prefers_explicit_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            fake_flutter = Path(tmp) / "flutter.bat"
            fake_flutter.write_text("@echo off\n", encoding="utf-8")
            self.assertEqual(resolve_flutter_path(str(fake_flutter)), str(fake_flutter))

    def test_resolve_flutter_path_ignores_missing_or_placeholder(self) -> None:
        with mock.patch("run_android_qa.shutil.which", return_value="/usr/bin/flutter"):
            self.assertEqual(resolve_flutter_path("<FLUTTER_PATH>"), "/usr/bin/flutter")
            self.assertEqual(resolve_flutter_path("/nonexistent/flutter"), "/usr/bin/flutter")

    def test_timeout_flushes_partial_logs_and_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            android_dir = Path(tmp)
            timeout_exc = subprocess.TimeoutExpired(
                cmd=["flutter", "test"],
                timeout=900,
                output=b"partial stdout bytes\n",
                stderr="partial stderr text\n",
            )
            with mock.patch("run_android_qa._run_cmd", side_effect=timeout_exc):
                passed, rc, timed_out, err = run_e2e_with_timeout(
                    ["flutter", "test"],
                    cwd=android_dir,
                    android_dir=android_dir,
                    timeout_s=900,
                )
            self.assertFalse(passed)
            self.assertIsNone(rc)
            self.assertTrue(timed_out)
            self.assertIn("900s", err)
            self.assertEqual((android_dir / "e2e_stdout.log").read_text(encoding="utf-8"), "partial stdout bytes\n")
            self.assertEqual((android_dir / "e2e_stderr.log").read_text(encoding="utf-8"), "partial stderr text\n")

    def test_run_android_qa_still_collects_logcat_after_timeout(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo_root = Path(tmp)
            (repo_root / "xaut_app").mkdir(parents=True)
            cfg_path = repo_root / "qa_local.json"
            fake_flutter = repo_root / "flutter"
            fake_flutter.write_text("#!/bin/sh\n", encoding="utf-8")
            cfg_path.write_text(
                json.dumps(
                    {
                        "android": {
                            "device_serial": "emulator-5554",
                            "adb_path": str(fake_flutter),
                            "flutter_path": str(fake_flutter),
                        }
                    }
                ),
                encoding="utf-8",
            )
            report_dir = repo_root / "report"

            def fake_run_cmd(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                joined = " ".join(args)
                if "integration_test/pre_release_e2e_test.dart" in joined:
                    raise subprocess.TimeoutExpired(cmd=args, timeout=900, output="stuck waiting", stderr=None)
                if "logcat" in joined and "-d" in joined:
                    return subprocess.CompletedProcess(
                        args=args,
                        returncode=0,
                        stdout="E AndroidRuntime: FATAL EXCEPTION: main\nCould not load libflutter.so\n",
                        stderr="",
                    )
                if "getprop" in joined:
                    return subprocess.CompletedProcess(args=args, returncode=0, stdout="x86_64,arm64-v8a\n", stderr="")
                return subprocess.CompletedProcess(args=args, returncode=0, stdout="", stderr="")

            with (
                mock.patch("run_android_qa._list_online_devices", return_value=["emulator-5554"]),
                mock.patch("run_android_qa._run_cmd", side_effect=fake_run_cmd),
                mock.patch(
                    "run_android_qa.subprocess.run",
                    return_value=subprocess.CompletedProcess(args=[], returncode=1, stdout=b"", stderr=b""),
                ),
            ):
                res = run_android_qa.run_android_qa(
                    repo_root=repo_root,
                    config_path=cfg_path,
                    report_dir=report_dir,
                )

            self.assertEqual(res["status"], "FAIL")
            self.assertTrue(res["e2e_timed_out"])
            self.assertEqual(res["logcat_error_count"], 1)
            self.assertIn("FATAL EXCEPTION", res["logcat_errors"][0])
            self.assertEqual(
                (report_dir / "android" / "e2e_stdout.log").read_text(encoding="utf-8"),
                "stuck waiting",
            )
            self.assertEqual(
                (report_dir / "android" / "e2e_stderr.log").read_text(encoding="utf-8"),
                "",
            )

    def test_capture_live_app_screenshot_starts_captures_and_stops(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            shot_path = Path(tmp) / "app_screen.png"
            calls: list[list[str]] = []

            def fake_run_cmd(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                calls.append(args)
                return subprocess.CompletedProcess(args=args, returncode=0, stdout="Status: ok\n", stderr="")

            def fake_sub_run(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[bytes]:
                calls.append(args)
                return subprocess.CompletedProcess(args=args, returncode=0, stdout=b"\x89PNG\r\n\x1a\nfake", stderr=b"")

            with (
                mock.patch("run_android_qa._run_cmd", side_effect=fake_run_cmd),
                mock.patch("run_android_qa.subprocess.run", side_effect=fake_sub_run),
            ):
                ok = capture_live_app_screenshot("adb", "emulator-5554", shot_path, wait_seconds=0)

            self.assertTrue(ok)
            self.assertTrue(shot_path.is_file())
            self.assertTrue(shot_path.read_bytes().startswith(b"\x89PNG"))
            self.assertEqual(len(calls), 4)
            self.assertIn("path", calls[0])
            self.assertIn("start", calls[1])
            self.assertIn("screencap", calls[2])
            self.assertIn("force-stop", calls[3])

    def test_capture_live_app_screenshot_reinstalls_fallback_apk_when_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            shot_path = Path(tmp) / "app_screen.png"
            fallback_apk = Path(tmp) / "app-debug.apk"
            fallback_apk.write_bytes(b"PK\x03\x04fakeapk")
            calls: list[list[str]] = []

            def fake_run_cmd(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                calls.append(args)
                if "pm" in args and "path" in args:
                    return subprocess.CompletedProcess(args=args, returncode=0, stdout="", stderr="")
                if "install" in args:
                    return subprocess.CompletedProcess(args=args, returncode=0, stdout="Success\n", stderr="")
                return subprocess.CompletedProcess(args=args, returncode=0, stdout="Status: ok\n", stderr="")

            def fake_sub_run(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[bytes]:
                calls.append(args)
                return subprocess.CompletedProcess(args=args, returncode=0, stdout=b"\x89PNG\r\n\x1a\nfake", stderr=b"")

            with (
                mock.patch("run_android_qa._run_cmd", side_effect=fake_run_cmd),
                mock.patch("run_android_qa.subprocess.run", side_effect=fake_sub_run),
            ):
                ok = capture_live_app_screenshot(
                    "adb",
                    "emulator-5554",
                    shot_path,
                    wait_seconds=0,
                    fallback_apk_path=fallback_apk,
                )

            self.assertTrue(ok)
            self.assertTrue(shot_path.is_file())
            self.assertEqual(len(calls), 5)
            self.assertIn("path", calls[0])
            self.assertIn("install", calls[1])
            self.assertIn(str(fallback_apk), calls[1])
            self.assertIn("start", calls[2])
            self.assertIn("screencap", calls[3])
            self.assertIn("force-stop", calls[4])

    def test_capture_live_app_screenshot_default_wait_seconds_is_8(self) -> None:
        sig = inspect.signature(capture_live_app_screenshot)
        self.assertEqual(sig.parameters["wait_seconds"].default, 8.0)
        self.assertIs(sig.parameters["force_install"].default, False)

    def test_capture_live_app_screenshot_force_install_overwrites_existing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            shot_path = Path(tmp) / "app_screen.png"
            main_apk = Path(tmp) / "app-debug.apk"
            main_apk.write_bytes(b"PK\x03\x04mainapk")
            calls: list[list[str]] = []

            def fake_run_cmd(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                calls.append(args)
                if "install" in args:
                    return subprocess.CompletedProcess(args=args, returncode=0, stdout="Success\n", stderr="")
                return subprocess.CompletedProcess(args=args, returncode=0, stdout="Status: ok\n", stderr="")

            def fake_sub_run(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[bytes]:
                calls.append(args)
                return subprocess.CompletedProcess(args=args, returncode=0, stdout=b"\x89PNG\r\n\x1a\nfake", stderr=b"")

            with (
                mock.patch("run_android_qa._run_cmd", side_effect=fake_run_cmd),
                mock.patch("run_android_qa.subprocess.run", side_effect=fake_sub_run),
            ):
                ok = capture_live_app_screenshot(
                    "adb",
                    "emulator-5554",
                    shot_path,
                    wait_seconds=0,
                    fallback_apk_path=main_apk,
                    force_install=True,
                )

            self.assertTrue(ok)
            self.assertTrue(shot_path.is_file())
            self.assertEqual(len(calls), 4)
            self.assertIn("install", calls[0])
            self.assertIn("-r", calls[0])
            self.assertIn(str(main_apk), calls[0])
            self.assertIn("start", calls[1])
            self.assertIn("screencap", calls[2])
            self.assertIn("force-stop", calls[3])

    def test_capture_live_app_screenshot_force_install_fails_gracefully(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            shot_path = Path(tmp) / "app_screen.png"
            main_apk = Path(tmp) / "app-debug.apk"
            main_apk.write_bytes(b"PK\x03\x04mainapk")
            calls: list[list[str]] = []

            def fake_run_cmd(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                calls.append(args)
                if "install" in args:
                    return subprocess.CompletedProcess(args=args, returncode=1, stdout="", stderr="INSTALL_FAILED")
                return subprocess.CompletedProcess(args=args, returncode=0, stdout="", stderr="")

            with mock.patch("run_android_qa._run_cmd", side_effect=fake_run_cmd):
                ok = capture_live_app_screenshot(
                    "adb",
                    "emulator-5554",
                    shot_path,
                    wait_seconds=0,
                    fallback_apk_path=main_apk,
                    force_install=True,
                )

            self.assertFalse(ok)
            self.assertFalse(shot_path.exists())
            self.assertEqual(len(calls), 2)
            self.assertIn("install", calls[0])
            self.assertIn("force-stop", calls[1])

    def test_build_main_debug_apk_success_and_failures(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            app_dir = Path(tmp)
            apk_path = app_dir / "build" / "app" / "outputs" / "flutter-apk" / "app-debug.apk"
            apk_path.parent.mkdir(parents=True)
            apk_path.write_bytes(b"PK\x03\x04debugapk")

            captured_cmd: list[str] = []

            def fake_ok(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
                captured_cmd.extend(args)
                self.assertEqual(kwargs.get("cwd"), app_dir)
                self.assertEqual(kwargs.get("timeout"), 123)
                return subprocess.CompletedProcess(args=args, returncode=0, stdout="Built\n", stderr="")

            with mock.patch("run_android_qa._run_cmd", side_effect=fake_ok):
                built = build_main_debug_apk("/usr/bin/flutter", app_dir, timeout_s=123)

            self.assertEqual(built, apk_path)
            self.assertEqual(
                captured_cmd,
                [
                    "/usr/bin/flutter",
                    "build",
                    "apk",
                    "--debug",
                    "--target=lib/main.dart",
                    "--no-pub",
                ],
            )

            def fake_fail(args: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                return subprocess.CompletedProcess(args=args, returncode=1, stdout="", stderr="boom")

            with mock.patch("run_android_qa._run_cmd", side_effect=fake_fail):
                self.assertIsNone(build_main_debug_apk("/usr/bin/flutter", app_dir))

            with mock.patch(
                "run_android_qa._run_cmd",
                side_effect=subprocess.TimeoutExpired(cmd=["flutter"], timeout=300),
            ):
                self.assertIsNone(build_main_debug_apk("/usr/bin/flutter", app_dir))

            apk_path.unlink()
            with mock.patch("run_android_qa._run_cmd", side_effect=fake_ok):
                self.assertIsNone(build_main_debug_apk("/usr/bin/flutter", app_dir, timeout_s=123))


if __name__ == "__main__":
    unittest.main()
