#!/usr/bin/env python3
"""Zero-dependency HTML -> Headless Edge/Chrome promo asset synthesizer.

Renders Apple / Product Hunt inspired showcase mockups and campus share posters
from real Android and Windows screenshots embedded as base64 data URIs.

Standard-library only. Compatible with Windows and Linux.
"""

from __future__ import annotations

import argparse
import base64
import html
import os
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

REQUIRED_ASSETS = (
    "android_01_schedule_glass",
    "android_02_grades_glass",
    "android_03_exams_glass",
    "android_04_settings_sheet",
    "android_05_schedule_classic",
    "windows_01_schedule_desktop",
)


@dataclass(frozen=True)
class PromoSpec:
    """Output asset specification."""

    filename: str
    width: int
    height: int
    title: str
    required_keys: tuple[str, ...]


PROMO_SPECS: tuple[PromoSpec, ...] = (
    PromoSpec(
        filename="readme_hero_banner.png",
        width=1600,
        height=820,
        title="README Hero Banner",
        required_keys=("windows_01_schedule_desktop", "android_01_schedule_glass"),
    ),
    PromoSpec(
        filename="readme_feature_01_schedule.png",
        width=900,
        height=1320,
        title="Feature 01 Schedule",
        required_keys=("android_01_schedule_glass",),
    ),
    PromoSpec(
        filename="readme_feature_02_grades.png",
        width=900,
        height=1320,
        title="Feature 02 Grades",
        required_keys=("android_02_grades_glass",),
    ),
    PromoSpec(
        filename="readme_feature_03_exams.png",
        width=900,
        height=1320,
        title="Feature 03 Exams",
        required_keys=("android_03_exams_glass",),
    ),
    PromoSpec(
        filename="readme_feature_04_dual_style.png",
        width=900,
        height=1320,
        title="Feature 04 Dual Style",
        required_keys=("android_04_settings_sheet", "android_05_schedule_classic"),
    ),
    PromoSpec(
        filename="campus_share_poster.png",
        width=1080,
        height=1920,
        title="Campus Share Poster",
        required_keys=(
            "android_01_schedule_glass",
            "android_02_grades_glass",
            "android_03_exams_glass",
        ),
    ),
)

_BASE_CSS = """
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  width: 100%;
  height: 100%;
  overflow: hidden;
  font-family: "Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Segoe UI", system-ui, sans-serif;
  color: #0f172a;
  -webkit-font-smoothing: antialiased;
}
.canvas {
  position: relative;
  width: 100%;
  height: 100%;
  overflow: hidden;
  background:
    radial-gradient(circle at 12% 14%, rgba(56, 189, 248, 0.34), transparent 44%),
    radial-gradient(circle at 86% 18%, rgba(129, 140, 248, 0.32), transparent 46%),
    radial-gradient(circle at 72% 88%, rgba(59, 130, 246, 0.24), transparent 42%),
    radial-gradient(circle at 18% 82%, rgba(167, 139, 250, 0.22), transparent 42%),
    linear-gradient(145deg, #eef6ff 0%, #f4f3ff 48%, #ebf4ff 100%);
}
.orb {
  position: absolute;
  border-radius: 999px;
  filter: blur(42px);
  pointer-events: none;
  opacity: 0.55;
}
.glass-pill {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  padding: 8px 16px;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.68);
  border: 1px solid rgba(255, 255, 255, 0.92);
  box-shadow: 0 8px 24px rgba(30, 64, 175, 0.08);
  backdrop-filter: blur(18px);
  font-size: 15px;
  font-weight: 600;
  color: #1e3a8a;
}
.logo-badge {
  width: 68px;
  height: 68px;
  border-radius: 20px;
  background: rgba(255, 255, 255, 0.88);
  border: 1px solid rgba(255, 255, 255, 0.96);
  box-shadow: 0 14px 32px rgba(37, 99, 235, 0.18), 0 4px 10px rgba(15, 23, 42, 0.06);
  display: flex;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  flex-shrink: 0;
}
.logo-badge img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.phone-frame {
  position: relative;
  border-radius: 40px;
  padding: 10px;
  background: linear-gradient(155deg, rgba(255,255,255,0.95) 0%, rgba(203,213,225,0.88) 45%, rgba(148,163,184,0.9) 100%);
  box-shadow:
    0 34px 70px rgba(15, 23, 42, 0.20),
    0 12px 26px rgba(30, 64, 175, 0.14),
    inset 0 1px 1px rgba(255, 255, 255, 0.95);
}
.phone-screen {
  position: relative;
  width: 100%;
  height: 100%;
  border-radius: 31px;
  overflow: hidden;
  background: #f8fbff;
  border: 1px solid rgba(15, 23, 42, 0.10);
}
.phone-screen img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: top center;
  display: block;
}
.desktop-shell {
  position: relative;
  border-radius: 18px;
  overflow: hidden;
  background: rgba(255, 255, 255, 0.86);
  border: 1px solid rgba(255, 255, 255, 0.95);
  box-shadow:
    0 36px 80px rgba(15, 23, 42, 0.22),
    0 12px 28px rgba(37, 99, 235, 0.16);
}
.desktop-bar {
  height: 30px;
  padding: 0 14px;
  display: flex;
  align-items: center;
  gap: 7px;
  background: linear-gradient(180deg, rgba(248,250,252,0.95), rgba(226,232,240,0.72));
  border-bottom: 1px solid rgba(148, 163, 184, 0.25);
}
.win-dot {
  width: 10px;
  height: 10px;
  border-radius: 999px;
}
.desktop-bar-title {
  margin-left: 8px;
  font-size: 12px;
  font-weight: 600;
  color: #475569;
  letter-spacing: 0.2px;
}
.desktop-body {
  width: 100%;
  height: calc(100% - 30px);
  background: #eef4fc;
  overflow: hidden;
}
.desktop-body img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: top left;
  display: block;
}
.missing-placeholder {
  width: 100%;
  height: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 28px;
  text-align: center;
  background: linear-gradient(155deg, #e0edff 0%, #ede9fe 100%);
  color: #334155;
  gap: 10px;
}
.missing-placeholder strong {
  font-size: 20px;
  color: #1e3a8a;
}
.missing-placeholder span {
  font-size: 14px;
  color: #475569;
}
.tag-row {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
}
.tag {
  padding: 7px 14px;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.72);
  border: 1px solid rgba(255, 255, 255, 0.92);
  box-shadow: 0 4px 12px rgba(30, 64, 175, 0.07);
  font-size: 14px;
  font-weight: 600;
  color: #1e40af;
}
"""


def detect_browser_executable(explicit_path: str = "") -> str | None:
    """Locate Microsoft Edge, Google Chrome, or Chromium executable."""
    if explicit_path:
        cand = Path(explicit_path)
        if cand.is_file():
            return str(cand)

    candidates: list[str] = []
    if sys.platform == "win32":
        for env_key, rel_parts in (
            (
                "ProgramFiles(x86)",
                (
                    ("Microsoft", "Edge", "Application", "msedge.exe"),
                    ("Google", "Chrome", "Application", "chrome.exe"),
                ),
            ),
            (
                "ProgramFiles",
                (
                    ("Microsoft", "Edge", "Application", "msedge.exe"),
                    ("Google", "Chrome", "Application", "chrome.exe"),
                ),
            ),
            (
                "LOCALAPPDATA",
                (
                    ("Microsoft", "Edge", "Application", "msedge.exe"),
                    ("Google", "Chrome", "Application", "chrome.exe"),
                ),
            ),
        ):
            root = os.environ.get(env_key, "").strip()
            if root:
                for parts in rel_parts:
                    candidates.append(str(Path(root).joinpath(*parts)))
    else:
        candidates.extend(
            [
                "/usr/bin/microsoft-edge",
                "/usr/bin/google-chrome",
                "/usr/bin/chromium",
                "/usr/bin/chromium-browser",
            ]
        )

    for path_str in candidates:
        if Path(path_str).is_file():
            return path_str

    for cmd_name in (
        "msedge",
        "msedge.exe",
        "chrome",
        "chrome.exe",
        "google-chrome",
        "chromium",
        "chromium-browser",
    ):
        found = shutil.which(cmd_name)
        if found:
            return found
    return None


def encode_image_data_uri(path: Path) -> str:
    """Encode a PNG/image file as a base64 data URI."""
    suffix = path.suffix.lower().lstrip(".")
    mime = "image/png" if suffix in ("", "png") else f"image/{suffix}"
    encoded = base64.b64encode(path.read_bytes()).decode("ascii")
    return f"data:{mime};base64,{encoded}"


def load_raw_data_uris(raw_dir: Path, logo_path: Path) -> tuple[dict[str, str], str, list[str]]:
    """Load available raw screenshots and app logo as base64 data URIs."""
    uris: dict[str, str] = {}
    missing: list[str] = []
    for key in REQUIRED_ASSETS:
        img_path = raw_dir / f"{key}.png"
        if img_path.is_file():
            uris[key] = encode_image_data_uri(img_path)
        else:
            missing.append(key)

    logo_uri = encode_image_data_uri(logo_path) if logo_path.is_file() else ""
    return uris, logo_uri, missing


def _img_or_placeholder(uri: str | None, label: str, alt: str) -> str:
    if uri:
        return f'<img src="{uri}" alt="{html.escape(alt)}" />'
    return (
        '<div class="missing-placeholder">'
        f'<strong>{html.escape(label)}</strong>'
        '<span>实机截图待采集</span>'
        '</div>'
    )


def _wrap_page(title: str, body_html: str, extra_css: str = "") -> str:
    return (
        "<!DOCTYPE html>\n"
        '<html lang="zh-CN">\n'
        "<head>\n"
        '<meta charset="utf-8" />\n'
        f"<title>{html.escape(title)}</title>\n"
        f"<style>{_BASE_CSS}\n{extra_css}</style>\n"
        "</head>\n"
        "<body>\n"
        f'<div class="canvas">{body_html}</div>\n'
        "</body>\n"
        "</html>\n"
    )


def _build_hero_banner_html(uris: dict[str, str], logo_uri: str) -> str:
    logo_html = (
        f'<div class="logo-badge"><img src="{logo_uri}" alt="金花助手 Logo" /></div>'
        if logo_uri
        else '<div class="logo-badge"><strong>金</strong></div>'
    )
    desktop_content = _img_or_placeholder(
        uris.get("windows_01_schedule_desktop"),
        "Windows 桌面端课表",
        "金花助手 Windows 桌面端",
    )
    phone_main = _img_or_placeholder(
        uris.get("android_01_schedule_glass"),
        "Android 液态玻璃课表",
        "金花助手 Android 课表",
    )
    phone_side = _img_or_placeholder(
        uris.get("android_02_grades_glass") or uris.get("android_03_exams_glass"),
        "Android 成绩与 GPA",
        "金花助手 Android 成绩",
    )
    extra_css = """
    .hero-wrap {
      position: relative;
      z-index: 2;
      display: flex;
      align-items: center;
      justify-content: space-between;
      width: 100%;
      height: 100%;
      padding: 64px 72px;
      gap: 36px;
    }
    .hero-left {
      width: 560px;
      display: flex;
      flex-direction: column;
      gap: 24px;
    }
    .brand-row {
      display: flex;
      align-items: center;
      gap: 18px;
    }
    .hero-title {
      font-size: 62px;
      font-weight: 800;
      letter-spacing: -1px;
      line-height: 1.08;
      background: linear-gradient(120deg, #0f172a 0%, #1d4ed8 58%, #6d28d9 100%);
      -webkit-background-clip: text;
      color: transparent;
    }
    .hero-sub {
      font-size: 24px;
      font-weight: 600;
      color: #1e293b;
      line-height: 1.45;
    }
    .hero-desc {
      font-size: 17px;
      line-height: 1.65;
      color: #475569;
    }
    .hero-right {
      position: relative;
      flex: 1;
      height: 680px;
    }
    .hero-desktop {
      position: absolute;
      right: 12px;
      top: 66px;
      width: 780px;
      height: 500px;
    }
    .hero-phone-main {
      position: absolute;
      left: 0;
      bottom: 24px;
      width: 256px;
      height: 540px;
      transform: rotate(-2.5deg);
      z-index: 4;
    }
    .hero-phone-side {
      position: absolute;
      right: -6px;
      bottom: 12px;
      width: 214px;
      height: 452px;
      transform: rotate(4deg);
      z-index: 3;
    }
    """
    body = f"""
    <div class="orb" style="width:420px;height:420px;left:-100px;top:-110px;background:#7dd3fc;"></div>
    <div class="orb" style="width:460px;height:460px;right:-120px;bottom:-140px;background:#a5b4fc;"></div>
    <div class="hero-wrap">
      <div class="hero-left">
        <div class="glass-pill" style="align-self:flex-start;">v3.1.0 · 开源免费 · 非官方学生社区项目</div>
        <div class="brand-row">
          {logo_html}
          <div>
            <div class="hero-title">金花助手</div>
            <div style="font-size:16px;color:#475569;font-weight:600;margin-top:4px;">Jinhua Assistant · XAUT</div>
          </div>
        </div>
        <div class="hero-sub">专为西理工同学打造的<br/>纯本地跨端教务助手</div>
        <div class="hero-desc">
          Android 与 Windows 双端同步体验，支持液态玻璃与经典 Material 3 双风格切换。课表、成绩、考试日程全部端侧 AES-256 加密存储。
        </div>
        <div class="tag-row">
          <span class="tag">无课周末自动收起</span>
          <span class="tag">6大节/13小节</span>
          <span class="tag">动态 GPA</span>
          <span class="tag">GPL-3.0 开源</span>
        </div>
      </div>
      <div class="hero-right">
        <div class="desktop-shell hero-desktop">
          <div class="desktop-bar">
            <span class="win-dot" style="background:#fb7185;"></span>
            <span class="win-dot" style="background:#fbbf24;"></span>
            <span class="win-dot" style="background:#34d399;"></span>
            <span class="desktop-bar-title">金花助手 · Windows 桌面端</span>
          </div>
          <div class="desktop-body">{desktop_content}</div>
        </div>
        <div class="phone-frame hero-phone-side"><div class="phone-screen">{phone_side}</div></div>
        <div class="phone-frame hero-phone-main"><div class="phone-screen">{phone_main}</div></div>
      </div>
    </div>
    """
    return _wrap_page("README Hero Banner", body, extra_css)


def _build_single_feature_html(
    *,
    title: str,
    badge: str,
    headline: str,
    subtitle: str,
    screenshot_uri: str | None,
    placeholder_label: str,
    pills: tuple[str, ...],
) -> str:
    extra_css = """
    .feat-wrap {
      position: relative;
      z-index: 2;
      width: 100%;
      height: 100%;
      padding: 66px 56px 56px;
      display: flex;
      flex-direction: column;
      align-items: center;
      text-align: center;
      justify-content: space-between;
    }
    .feat-head {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 16px;
    }
    .feat-title {
      font-size: 46px;
      font-weight: 800;
      letter-spacing: -0.6px;
      line-height: 1.18;
      background: linear-gradient(125deg, #0f172a 0%, #1d4ed8 62%, #6d28d9 100%);
      -webkit-background-clip: text;
      color: transparent;
    }
    .feat-sub {
      font-size: 20px;
      font-weight: 500;
      color: #475569;
      line-height: 1.5;
      max-width: 720px;
    }
    .feat-phone {
      width: 446px;
      height: 928px;
      margin: 14px auto 0;
    }
    """
    pill_html = "".join(f'<span class="tag">{html.escape(p)}</span>' for p in pills)
    img_html = _img_or_placeholder(screenshot_uri, placeholder_label, headline)
    body = f"""
    <div class="orb" style="width:420px;height:420px;left:-90px;top:60px;background:#7dd3fc;"></div>
    <div class="orb" style="width:460px;height:460px;right:-100px;bottom:20px;background:#c4b5fd;"></div>
    <div class="feat-wrap">
      <div class="feat-head">
        <div class="glass-pill">{html.escape(badge)}</div>
        <div class="feat-title">{html.escape(headline)}</div>
        <div class="feat-sub">{html.escape(subtitle)}</div>
        <div class="tag-row" style="justify-content:center;">{pill_html}</div>
      </div>
      <div class="phone-frame feat-phone"><div class="phone-screen">{img_html}</div></div>
    </div>
    """
    return _wrap_page(title, body, extra_css)


def _build_dual_style_html(uris: dict[str, str]) -> str:
    extra_css = """
    .dual-wrap {
      position: relative;
      z-index: 2;
      width: 100%;
      height: 100%;
      padding: 66px 48px 56px;
      display: flex;
      flex-direction: column;
      align-items: center;
      text-align: center;
      justify-content: space-between;
    }
    .dual-head {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 16px;
    }
    .dual-title {
      font-size: 46px;
      font-weight: 800;
      letter-spacing: -0.6px;
      line-height: 1.18;
      background: linear-gradient(125deg, #0f172a 0%, #1d4ed8 60%, #7c3aed 100%);
      -webkit-background-clip: text;
      color: transparent;
    }
    .dual-sub {
      font-size: 20px;
      font-weight: 500;
      color: #475569;
      line-height: 1.5;
    }
    .dual-stage {
      position: relative;
      width: 780px;
      height: 930px;
      margin-top: 12px;
    }
    .dual-phone-left {
      position: absolute;
      left: 14px;
      top: 46px;
      width: 392px;
      height: 822px;
      transform: rotate(-3.5deg);
      z-index: 3;
    }
    .dual-phone-right {
      position: absolute;
      right: 14px;
      top: 14px;
      width: 392px;
      height: 822px;
      transform: rotate(3deg);
      z-index: 2;
    }
    .dual-label {
      position: absolute;
      bottom: 18px;
      padding: 8px 16px;
      border-radius: 999px;
      background: rgba(255,255,255,0.82);
      border: 1px solid rgba(255,255,255,0.95);
      box-shadow: 0 10px 26px rgba(15,23,42,0.12);
      font-size: 15px;
      font-weight: 700;
      color: #1e3a8a;
      z-index: 5;
    }
    """
    left_img = _img_or_placeholder(
        uris.get("android_04_settings_sheet"),
        "设置与关于抽屉",
        "分层设置与关于抽屉",
    )
    right_img = _img_or_placeholder(
        uris.get("android_05_schedule_classic"),
        "经典 Material 3 样式",
        "经典 Material 3 课表",
    )
    body = f"""
    <div class="orb" style="width:430px;height:430px;left:-100px;top:90px;background:#7dd3fc;"></div>
    <div class="orb" style="width:430px;height:430px;right:-100px;bottom:60px;background:#c4b5fd;"></div>
    <div class="dual-wrap">
      <div class="dual-head">
        <div class="glass-pill">双风格引擎 · 自由切换</div>
        <div class="dual-title">液态玻璃 & 经典样式并存</div>
        <div class="dual-sub">分层设置抽屉收纳全局偏好，支持减弱透明、触觉反馈与无课周末开关</div>
        <div class="tag-row" style="justify-content:center;">
          <span class="tag">分层设置抽屉</span>
          <span class="tag">减弱透明无障碍</span>
          <span class="tag">Material 3 原生可选</span>
        </div>
      </div>
      <div class="dual-stage">
        <div class="phone-frame dual-phone-left"><div class="phone-screen">{left_img}</div></div>
        <div class="phone-frame dual-phone-right"><div class="phone-screen">{right_img}</div></div>
        <div class="dual-label" style="left:98px;">设置与关于分层抽屉</div>
        <div class="dual-label" style="right:96px;">经典 Material 3 样式</div>
      </div>
    </div>
    """
    return _wrap_page("Feature 04 Dual Style", body, extra_css)


def _build_campus_poster_html(uris: dict[str, str], logo_uri: str) -> str:
    logo_html = (
        f'<div class="logo-badge" style="width:88px;height:88px;border-radius:26px;"><img src="{logo_uri}" alt="金花助手 Logo" /></div>'
        if logo_uri
        else '<div class="logo-badge" style="width:88px;height:88px;"><strong>金</strong></div>'
    )
    left_img = _img_or_placeholder(uris.get("android_02_grades_glass"), "成绩与 GPA", "成绩页")
    center_img = _img_or_placeholder(uris.get("android_01_schedule_glass"), "液态玻璃课表", "课表页")
    right_img = _img_or_placeholder(uris.get("android_03_exams_glass"), "考试倒计时", "考试页")

    extra_css = """
    .poster-wrap {
      position: relative;
      z-index: 2;
      width: 100%;
      height: 100%;
      padding: 68px 58px 56px;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: space-between;
    }
    .poster-top {
      display: flex;
      flex-direction: column;
      align-items: center;
      text-align: center;
      gap: 18px;
    }
    .poster-brand {
      display: flex;
      align-items: center;
      gap: 20px;
    }
    .poster-title {
      font-size: 64px;
      font-weight: 800;
      letter-spacing: -1px;
      background: linear-gradient(125deg, #0f172a 0%, #1d4ed8 58%, #6d28d9 100%);
      -webkit-background-clip: text;
      color: transparent;
    }
    .poster-tagline {
      font-size: 30px;
      font-weight: 700;
      color: #1e293b;
      line-height: 1.35;
    }
    .poster-stage {
      position: relative;
      width: 960px;
      height: 760px;
      margin-top: 8px;
    }
    .fan-left {
      position: absolute;
      left: 24px;
      top: 76px;
      width: 306px;
      height: 640px;
      transform: rotate(-8deg);
      z-index: 2;
    }
    .fan-right {
      position: absolute;
      right: 24px;
      top: 76px;
      width: 306px;
      height: 640px;
      transform: rotate(8deg);
      z-index: 2;
    }
    .fan-center {
      position: absolute;
      left: 50%;
      top: 12px;
      width: 344px;
      height: 720px;
      transform: translateX(-50%);
      z-index: 4;
    }
    .grid-cards {
      width: 100%;
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 20px;
    }
    .feature-card {
      padding: 26px 28px;
      border-radius: 26px;
      background: rgba(255, 255, 255, 0.72);
      border: 1px solid rgba(255, 255, 255, 0.94);
      box-shadow: 0 14px 32px rgba(30, 64, 175, 0.08);
      backdrop-filter: blur(18px);
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .feature-card h3 {
      font-size: 24px;
      font-weight: 800;
      color: #1e3a8a;
    }
    .feature-card p {
      font-size: 16.5px;
      line-height: 1.55;
      color: #475569;
    }
    .poster-footer {
      width: 100%;
      padding: 26px 32px;
      border-radius: 26px;
      background: linear-gradient(135deg, rgba(15, 23, 42, 0.92) 0%, rgba(30, 58, 138, 0.92) 100%);
      color: #f8fafc;
      display: flex;
      align-items: center;
      justify-content: space-between;
      box-shadow: 0 18px 40px rgba(15, 23, 42, 0.22);
    }
    .footer-repo {
      font-size: 24px;
      font-weight: 700;
      color: #e0f2fe;
      letter-spacing: 0.2px;
    }
    .footer-note {
      font-size: 15px;
      color: rgba(241, 245, 249, 0.85);
      margin-top: 6px;
    }
    .footer-pill {
      padding: 12px 20px;
      border-radius: 999px;
      background: rgba(255, 255, 255, 0.14);
      border: 1px solid rgba(255, 255, 255, 0.28);
      font-size: 16px;
      font-weight: 700;
      color: #ffffff;
      white-space: nowrap;
    }
    """
    body = f"""
    <div class="orb" style="width:520px;height:520px;left:-140px;top:-120px;background:#7dd3fc;"></div>
    <div class="orb" style="width:540px;height:540px;right:-150px;top:420px;background:#a5b4fc;"></div>
    <div class="orb" style="width:480px;height:480px;left:-120px;bottom:140px;background:#c4b5fd;"></div>
    <div class="poster-wrap">
      <div class="poster-top">
        <div class="glass-pill">西安理工大学 · Android & Windows 跨端教务工具</div>
        <div class="poster-brand">
          {logo_html}
          <div style="text-align:left;">
            <div class="poster-title">金花助手</div>
            <div style="font-size:18px;font-weight:700;color:#475569;">Jinhua Assistant · v3.1.0</div>
          </div>
        </div>
        <div class="poster-tagline">轻盈通透的校园课表、成绩与考试日程助手</div>
      </div>

      <div class="poster-stage">
        <div class="phone-frame fan-left"><div class="phone-screen">{left_img}</div></div>
        <div class="phone-frame fan-right"><div class="phone-screen">{right_img}</div></div>
        <div class="phone-frame fan-center"><div class="phone-screen">{center_img}</div></div>
      </div>

      <div class="grid-cards">
        <div class="feature-card">
          <h3>无课周末自动收起</h3>
          <p>固定 6 大节 / 13 小节标准作息，5 列宽卡片清晰呈现教室地点。</p>
        </div>
        <div class="feature-card">
          <h3>多学期动态 GPA</h3>
          <p>支持百分制、五级制与二级制自动换算，按学期实时汇总学分绩点。</p>
        </div>
        <div class="feature-card">
          <h3>考试智能倒计时</h3>
          <p>临近场次自动置顶高亮，已结束场次沉底归档，界面清爽纯粹。</p>
        </div>
        <div class="feature-card">
          <h3>纯本地 AES-256 加密</h3>
          <p>数据仅存个人设备，无云端服务器，随时可一键撤回同意并清空。</p>
        </div>
      </div>

      <div class="poster-footer">
        <div>
          <div class="footer-repo">github.com/korty258/xaut-assistant</div>
          <div class="footer-note">完全开源免费 · 非官方学生社区项目 · GPL-3.0 协议</div>
        </div>
        <div class="footer-pill">开源免费</div>
      </div>
    </div>
    """
    return _wrap_page("Campus Share Poster", body, extra_css)


def build_promo_html_map(uris: dict[str, str], logo_uri: str) -> dict[str, str]:
    """Generate self-contained HTML strings for all 6 promo assets."""
    return {
        "readme_hero_banner.png": _build_hero_banner_html(uris, logo_uri),
        "readme_feature_01_schedule.png": _build_single_feature_html(
            title="Feature 01 Schedule",
            badge="核心亮点 01 · 智能课表",
            headline="无课周末自动收起",
            subtitle="固定 6 大节 / 13 小节标准作息，工作日宽卡片清晰呈现两行教室",
            screenshot_uri=uris.get("android_01_schedule_glass"),
            placeholder_label="Android 液态玻璃课表",
            pills=("5列宽卡片", "动态周次对齐", "两行教室完整展示"),
        ),
        "readme_feature_02_grades.png": _build_single_feature_html(
            title="Feature 02 Grades",
            badge="核心亮点 02 · 成绩分析",
            headline="多学期动态 GPA",
            subtitle="兼容百分制 / 五级制 / 二级制，按学期与全学业实时汇总统计",
            screenshot_uri=uris.get("android_02_grades_glass"),
            placeholder_label="Android 成绩与 GPA 页",
            pills=("西理工官方换算", "分学期筛选", "端侧加密缓存"),
        ),
        "readme_feature_03_exams.png": _build_single_feature_html(
            title="Feature 03 Exams",
            badge="核心亮点 03 · 考试日程",
            headline="智能倒计时与排序",
            subtitle="临近考试醒目置顶，已结束自动沉底归档，信息纯粹零冗余",
            screenshot_uri=uris.get("android_03_exams_glass"),
            placeholder_label="Android 考试倒计时页",
            pills=("临近自动置顶", "已结束沉底", "支持导出系统日历"),
        ),
        "readme_feature_04_dual_style.png": _build_dual_style_html(uris),
        "campus_share_poster.png": _build_campus_poster_html(uris, logo_uri),
    }


def build_headless_screenshot_cmd(
    *,
    browser_path: str,
    html_path: Path,
    out_png: Path,
    width: int,
    height: int,
    scale_factor: int = 2,
) -> list[str]:
    """Construct the headless Edge/Chrome screenshot CLI command."""
    return [
        browser_path,
        "--headless=new",
        "--disable-gpu",
        "--no-first-run",
        "--no-default-browser-check",
        "--hide-scrollbars",
        f"--force-device-scale-factor={scale_factor}",
        f"--window-size={width},{height}",
        f"--screenshot={out_png.resolve()}",
        html_path.resolve().as_uri(),
    ]


def render_all_promo_assets(
    *,
    raw_dir: Path,
    out_dir: Path,
    logo_path: Path,
    browser_path: str = "",
    keep_html: bool = False,
    strict: bool = False,
    scale_factor: int = 2,
) -> list[Path]:
    """Render all 6 promo assets into `<out_dir>/final/`."""
    resolved_browser = detect_browser_executable(browser_path)
    if not resolved_browser:
        raise RuntimeError(
            "Could not locate headless Edge/Chrome/Chromium executable. "
            "Pass --browser <path> or install Microsoft Edge / Google Chrome."
        )

    uris, logo_uri, missing = load_raw_data_uris(raw_dir, logo_path)
    if missing:
        msg = f"Missing raw screenshot(s) in {raw_dir}: {', '.join(missing)}"
        if strict:
            raise FileNotFoundError(msg)
        print(f"[render_promo_assets][WARN] {msg}; using graceful fallback placeholders.", file=sys.stderr)

    html_map = build_promo_html_map(uris, logo_uri)
    final_dir = out_dir / "final"
    final_dir.mkdir(parents=True, exist_ok=True)

    written: list[Path] = []
    if keep_html:
        html_dir = out_dir / "html"
        html_dir.mkdir(parents=True, exist_ok=True)
        _render_specs(
            resolved_browser=resolved_browser,
            html_dir=html_dir,
            final_dir=final_dir,
            html_map=html_map,
            scale_factor=scale_factor,
            written=written,
        )
    else:
        with tempfile.TemporaryDirectory(prefix="jinhua_promo_html_") as tmp:
            _render_specs(
                resolved_browser=resolved_browser,
                html_dir=Path(tmp),
                final_dir=final_dir,
                html_map=html_map,
                scale_factor=scale_factor,
                written=written,
            )

    return written


def _render_specs(
    *,
    resolved_browser: str,
    html_dir: Path,
    final_dir: Path,
    html_map: dict[str, str],
    scale_factor: int,
    written: list[Path],
) -> None:
    for spec in PROMO_SPECS:
        html_path = html_dir / f"{Path(spec.filename).stem}.html"
        out_png = final_dir / spec.filename
        html_path.write_text(html_map[spec.filename], encoding="utf-8")

        cmd = build_headless_screenshot_cmd(
            browser_path=resolved_browser,
            html_path=html_path,
            out_png=out_png,
            width=spec.width,
            height=spec.height,
            scale_factor=scale_factor,
        )
        proc = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=90,
            check=False,
        )
        if proc.returncode != 0 or not out_png.is_file():
            raise RuntimeError(
                f"Headless browser failed for {spec.filename} (exit={proc.returncode}): "
                f"{proc.stderr.strip() or proc.stdout.strip()}"
            )
        written.append(out_png)
        print(f"[render_promo_assets] Generated {out_png} ({spec.width}x{spec.height} @{scale_factor}x)")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Synthesize promo banners and posters from raw screenshots.")
    parser.add_argument("--raw-dir", default="qa_reports/promo_out/raw", help="Directory containing raw PNG screenshots.")
    parser.add_argument("--out-dir", default="qa_reports/promo_out", help="Output base directory (writes to <out-dir>/final/).")
    parser.add_argument("--logo", default="", help="Path to app logo PNG (defaults to xaut_app/assets/logo.png).")
    parser.add_argument("--browser", default="", help="Explicit path to Edge/Chrome/Chromium executable.")
    parser.add_argument("--scale-factor", type=int, default=2, help="Device scale factor (default: 2).")
    parser.add_argument("--keep-html", action="store_true", help="Preserve generated HTML files in <out-dir>/html/.")
    parser.add_argument("--strict", action="store_true", help="Fail immediately if any raw screenshot is missing.")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parents[2]
    raw_dir = Path(args.raw_dir)
    if not raw_dir.is_absolute():
        raw_dir = repo_root / raw_dir
    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = repo_root / out_dir
    logo_path = Path(args.logo) if args.logo else (repo_root / "xaut_app" / "assets" / "logo.png")
    if not logo_path.is_absolute():
        logo_path = repo_root / logo_path

    render_all_promo_assets(
        raw_dir=raw_dir,
        out_dir=out_dir,
        logo_path=logo_path,
        browser_path=args.browser,
        keep_html=args.keep_html,
        strict=args.strict,
        scale_factor=args.scale_factor,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
