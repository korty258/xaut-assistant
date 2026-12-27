#!/usr/bin/env python3
"""Unit tests for promo screenshot & poster synthesis scripts."""

from __future__ import annotations

import base64
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

PROMO_DIR = Path(__file__).resolve().parent
if str(PROMO_DIR) not in sys.path:
    sys.path.insert(0, str(PROMO_DIR))

import render_promo_assets  # noqa: E402
import run_promo_pipeline  # noqa: E402

TINY_PNG = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
)


class TestBrowserDetection(unittest.TestCase):
    def test_explicit_browser_path_wins(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / "msedge.exe"
            exe.write_bytes(b"")
            self.assertEqual(
                render_promo_assets.detect_browser_executable(str(exe)),
                str(exe),
            )

    def test_windows_standard_path_detection(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            edge = Path(tmp) / "Microsoft" / "Edge" / "Application" / "msedge.exe"
            edge.parent.mkdir(parents=True)
            edge.write_bytes(b"")
            with (
                mock.patch("render_promo_assets.sys.platform", "win32"),
                mock.patch.dict(
                    "render_promo_assets.os.environ",
                    {"ProgramFiles(x86)": tmp, "ProgramFiles": "", "LOCALAPPDATA": ""},
                    clear=False,
                ),
            ):
                found = render_promo_assets.detect_browser_executable()
                self.assertEqual(found, str(edge))

    def test_path_fallback_when_no_standard_binary(self) -> None:
        with (
            mock.patch("render_promo_assets.sys.platform", "linux"),
            mock.patch("render_promo_assets.Path.is_file", return_value=False),
            mock.patch("render_promo_assets.shutil.which", return_value="/usr/bin/chromium"),
        ):
            self.assertEqual(
                render_promo_assets.detect_browser_executable(),
                "/usr/bin/chromium",
            )


class TestHtmlTemplatesAndCompliance(unittest.TestCase):
    def test_html_embeds_base64_and_has_no_seat_number(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raw_dir = Path(tmp) / "raw"
            raw_dir.mkdir()
            for key in render_promo_assets.REQUIRED_ASSETS:
                (raw_dir / f"{key}.png").write_bytes(TINY_PNG)
            logo = Path(tmp) / "logo.png"
            logo.write_bytes(TINY_PNG)

            uris, logo_uri, missing = render_promo_assets.load_raw_data_uris(raw_dir, logo)
            self.assertEqual(missing, [])
            self.assertTrue(logo_uri.startswith("data:image/png;base64,"))
            html_map = render_promo_assets.build_promo_html_map(uris, logo_uri)
            self.assertEqual(len(html_map), 6)
            for name, doc in html_map.items():
                self.assertIn("data:image/png;base64,", doc, name)
                self.assertNotIn("座位号", doc, f"Forbidden seat number found in {name}")
                self.assertNotIn("绩点: -1", doc, f"Forbidden -1 GPA found in {name}")

            self.assertIn("korty258/xaut-assistant", html_map["campus_share_poster.png"])
            self.assertIn("GPL-3.0", html_map["campus_share_poster.png"])
            self.assertIn("无课周末自动收起", html_map["readme_feature_01_schedule.png"])
            hero_doc = html_map["readme_hero_banner.png"]
            self.assertNotIn("desktop-bar", hero_doc)
            self.assertIn("height: 100%;", hero_doc)
            self.assertIn("display: grid;", hero_doc)
            self.assertIn("grid-template-columns: repeat(2, max-content);", hero_doc)
            self.assertIn("gap: 10px 12px;", hero_doc)
            for label in (
                "无课周末自动收起",
                "AES-256 端侧加密",
                "动态 GPA 演算",
                "GPL-3.0 开源免费",
            ):
                self.assertIn(f'<span class="tag">{label}</span>', hero_doc)

    def test_missing_raw_assets_graceful_vs_strict(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raw_dir = Path(tmp) / "raw"
            raw_dir.mkdir()
            out_dir = Path(tmp) / "out"
            logo = Path(tmp) / "logo.png"
            logo.write_bytes(TINY_PNG)
            browser = Path(tmp) / "browser.exe"
            browser.write_bytes(b"")

            with self.assertRaises(FileNotFoundError):
                render_promo_assets.render_all_promo_assets(
                    raw_dir=raw_dir,
                    out_dir=out_dir,
                    logo_path=logo,
                    browser_path=str(browser),
                    strict=True,
                )

            def fake_run(cmd: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                for part in cmd:
                    if part.startswith("--screenshot="):
                        Path(part.split("=", 1)[1]).write_bytes(TINY_PNG)
                return subprocess.CompletedProcess(args=cmd, returncode=0, stdout="", stderr="")

            with mock.patch("render_promo_assets.subprocess.run", side_effect=fake_run):
                written = render_promo_assets.render_all_promo_assets(
                    raw_dir=raw_dir,
                    out_dir=out_dir,
                    logo_path=logo,
                    browser_path=str(browser),
                    keep_html=True,
                    strict=False,
                )
            self.assertEqual(len(written), 6)
            self.assertTrue((out_dir / "html" / "readme_hero_banner.html").is_file())
            self.assertIn(
                "实机截图待采集",
                (out_dir / "html" / "readme_hero_banner.html").read_text(encoding="utf-8"),
            )


class TestHeadlessCommandAndRenderer(unittest.TestCase):
    def test_build_headless_screenshot_cmd(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            html_path = Path(tmp) / "hero.html"
            out_png = Path(tmp) / "hero.png"
            html_path.write_text("<html></html>", encoding="utf-8")
            cmd = render_promo_assets.build_headless_screenshot_cmd(
                browser_path="/usr/bin/chromium",
                html_path=html_path,
                out_png=out_png,
                width=1600,
                height=820,
                scale_factor=2,
            )
            self.assertEqual(cmd[0], "/usr/bin/chromium")
            self.assertIn("--headless=new", cmd)
            self.assertIn("--disable-gpu", cmd)
            self.assertIn("--hide-scrollbars", cmd)
            self.assertIn("--force-device-scale-factor=2", cmd)
            self.assertIn("--window-size=1600,820", cmd)
            self.assertIn(f"--screenshot={out_png.resolve()}", cmd)
            self.assertTrue(cmd[-1].startswith("file://"))

    def test_promo_spec_default_scales_and_override(self) -> None:
        scale_map = {spec.filename: spec.default_scale for spec in render_promo_assets.PROMO_SPECS}
        self.assertEqual(scale_map["readme_hero_banner.png"], 1)
        self.assertEqual(scale_map["readme_feature_01_schedule.png"], 1)
        self.assertEqual(scale_map["readme_feature_02_grades.png"], 1)
        self.assertEqual(scale_map["readme_feature_03_exams.png"], 1)
        self.assertEqual(scale_map["readme_feature_04_dual_style.png"], 1)
        self.assertEqual(scale_map["campus_share_poster.png"], 2)

        with tempfile.TemporaryDirectory() as tmp:
            raw_dir = Path(tmp) / "raw"
            raw_dir.mkdir()
            out_dir = Path(tmp) / "out"
            logo = Path(tmp) / "logo.png"
            logo.write_bytes(TINY_PNG)
            browser = Path(tmp) / "browser.exe"
            browser.write_bytes(b"")

            seen_scales: dict[str, str] = {}

            def fake_run(cmd: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
                shot_path: Path | None = None
                scale_flag = ""
                for part in cmd:
                    if part.startswith("--screenshot="):
                        shot_path = Path(part.split("=", 1)[1])
                        shot_path.write_bytes(TINY_PNG)
                    elif part.startswith("--force-device-scale-factor="):
                        scale_flag = part.split("=", 1)[1]
                if shot_path is not None:
                    seen_scales[shot_path.name] = scale_flag
                return subprocess.CompletedProcess(args=cmd, returncode=0, stdout="", stderr="")

            with mock.patch("render_promo_assets.subprocess.run", side_effect=fake_run):
                render_promo_assets.render_all_promo_assets(
                    raw_dir=raw_dir,
                    out_dir=out_dir,
                    logo_path=logo,
                    browser_path=str(browser),
                    scale_factor=None,
                )
            self.assertEqual(seen_scales["readme_hero_banner.png"], "1")
            self.assertEqual(seen_scales["readme_feature_01_schedule.png"], "1")
            self.assertEqual(seen_scales["campus_share_poster.png"], "2")

            seen_scales.clear()
            with mock.patch("render_promo_assets.subprocess.run", side_effect=fake_run):
                render_promo_assets.render_all_promo_assets(
                    raw_dir=raw_dir,
                    out_dir=out_dir,
                    logo_path=logo,
                    browser_path=str(browser),
                    scale_factor=3,
                )
            self.assertTrue(all(v == "3" for v in seen_scales.values()))


class TestPromoPipeline(unittest.TestCase):
    def test_build_android_drive_cmd(self) -> None:
        cmd = run_promo_pipeline.build_android_drive_cmd(
            "flutter",
            "emulator-5554",
            include_no_pub=True,
        )
        self.assertEqual(
            cmd,
            [
                "flutter",
                "drive",
                "--driver=test_driver/promo_driver.dart",
                "--target=integration_test/promo_screenshot_capture_test.dart",
                "-d",
                "emulator-5554",
                "--no-pub",
            ],
        )

    def test_parse_args_flags(self) -> None:
        args = run_promo_pipeline.parse_args(
            [
                "--skip-android",
                "--zip",
                "dist/win.zip",
                "--keep-html",
                "--render-only",
                "qa_reports/raw",
            ]
        )
        self.assertTrue(args.skip_android)
        self.assertFalse(args.skip_windows)
        self.assertEqual(args.zip_path, "dist/win.zip")
        self.assertTrue(args.keep_html)
        self.assertEqual(args.render_only, "qa_reports/raw")

    def test_serial_execution_order(self) -> None:
        events: list[str] = []

        def fake_android(**_kwargs: object) -> bool:
            events.append("android")
            return True

        def fake_windows(**kwargs: object) -> bool:
            events.append(f"windows:{kwargs['zip_path']}")
            return True

        def fake_render(**kwargs: object) -> list[Path]:
            events.append(f"render:{kwargs['keep_html']}")
            return [Path("a.png")]

        rc = run_promo_pipeline.main(
            ["--zip", "bundle.zip", "--keep-html", "--out-dir", "qa_reports/test_promo"],
            deps={"android": fake_android, "windows": fake_windows, "render": fake_render},
        )
        self.assertEqual(rc, 0)
        self.assertEqual(events, ["android", "windows:bundle.zip", "render:True"])

    def test_render_only_skips_android_and_windows(self) -> None:
        events: list[str] = []

        def fake_android(**_kwargs: object) -> bool:
            events.append("android")
            return True

        def fake_windows(**_kwargs: object) -> bool:
            events.append("windows")
            return True

        def fake_render(**kwargs: object) -> list[Path]:
            events.append(f"render:{Path(kwargs['raw_dir']).name}")
            return []

        rc = run_promo_pipeline.main(
            ["--render-only", "qa_reports/custom_raw", "--out-dir", "qa_reports/test_promo"],
            deps={"android": fake_android, "windows": fake_windows, "render": fake_render},
        )
        self.assertEqual(rc, 0)
        self.assertEqual(events, ["render:custom_raw"])

    def test_build_windows_capture_cmd(self) -> None:
        cmd = run_promo_pipeline.build_windows_capture_cmd(
            ps_script=Path("scripts/promo/capture_windows_promo.ps1"),
            config_path=Path("scripts/qa/qa_local.json"),
            raw_dir=Path("qa_reports/raw"),
            zip_path="local.zip",
            release_tag="v3.1.0",
        )
        self.assertEqual(cmd[0], "powershell.exe")
        self.assertIn("-ZipPath", cmd)
        self.assertIn("local.zip", cmd)
        self.assertIn("-ReleaseTag", cmd)
        self.assertIn("v3.1.0", cmd)


class TestGuestWindowsPromoScript(unittest.TestCase):
    def test_focus_and_pixel_ready_polling_contract(self) -> None:
        script_path = PROMO_DIR / "guest_windows_promo.ps1"
        content = script_path.read_text(encoding="utf-8")

        self.assertIn("CountInteriorColoredPixels(Rectangle rect)", content)
        self.assertIn("bmp.Width * 0.10", content)
        self.assertIn("bmp.Width * 0.90", content)
        self.assertIn("bmp.Height * 0.18", content)
        self.assertIn("bmp.Height * 0.82", content)
        self.assertIn("y += 3", content)
        self.assertIn("x += 3", content)
        self.assertIn("Math.Max(r, Math.Max(g, b)) - Math.Min(r, Math.Min(g, b))", content)
        self.assertIn("spread >= 20", content)

        # Ensure immediate foreground focus occurs before ENC:v2 polling.
        focus_call = "[PromoWinCapture]::FocusWindow($hwnd)"
        focus_idx = content.index(focus_call)
        init_idx = content.index("Initialize-WindowCaptureType", content.index("if (-not $windowFound)"))
        enc_idx = content.index('Contains("ENC:v2:")')
        self.assertLess(init_idx, enc_idx)
        self.assertLess(focus_idx, enc_idx)

        # Ensure pixel polling loop and diagnostic JSON fields are present.
        self.assertIn("[int]$RenderReadyTimeoutSeconds = 25", content)
        self.assertIn("[int]$MinColoredPixels = 250", content)
        self.assertIn("CountInteriorColoredPixels($bounds)", content)
        self.assertIn("Start-Sleep -Milliseconds 1000", content)
        self.assertIn("Start-Sleep -Milliseconds 1500", content)
        self.assertIn("colored_pixels", content)
        self.assertIn("render_wait_ms", content)
        self.assertIn("warning", content)


if __name__ == "__main__":
    unittest.main()
