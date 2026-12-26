#!/usr/bin/env python3
"""Brand the platform folders that `flutter create` generates in CI.

Run after:  flutter create --platforms=<android|ios> --org com.alexgodly --project-name movienight .
Sets the app name, the version label, permissions for notifications, background
checks and in-app updates, and the Movie Night icons. Fails loudly if a template
file it expects has changed shape.
"""
import os
import pathlib
import re
import sys

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
BRAND = ROOT / "assets/branding"
NAME = "Movie Night"
BG = "#0B0B10"


def app_label():
    m = re.search(r"kAppVersionLabel = '([0-9.]+)'", (ROOT / "lib/src/config.dart").read_text(encoding="utf-8"))
    if not m:
        sys.exit("kAppVersionLabel not found in lib/src/config.dart")
    return m.group(1)


def edit(path, fn, required=True):
    p = ROOT / path
    if not p.exists():
        if required:
            sys.exit(f"Missing generated file: {path}")
        return
    before = p.read_text(encoding="utf-8")
    after = fn(before)
    if after != before:
        p.write_text(after, encoding="utf-8")


# ---- Android ----
OTA_PROVIDER = """
        <provider
            android:name="sk.fourq.otaupdate.OtaUpdateFileProvider"
            android:authorities="${applicationId}.ota_update_provider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/ota_filepaths" />
        </provider>
        <receiver android:name="sk.fourq.otaupdate.InstallResultReceiver" android:exported="false">
            <intent-filter>
                <action android:name="${applicationId}.ACTION_INSTALL_COMPLETE"/>
            </intent-filter>
        </receiver>
"""

OTA_PATHS = """<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <files-path name="internal_apk_storage" path="ota_update/"/>
</paths>
"""


def android_manifest(text):
    for perm in ("INTERNET", "POST_NOTIFICATIONS", "RECEIVE_BOOT_COMPLETED", "REQUEST_INSTALL_PACKAGES", "WAKE_LOCK", "VIBRATE"):
        if f"android.permission.{perm}" not in text:
            text = re.sub(r"(<manifest[^>]*>)", rf'\1\n    <uses-permission android:name="android.permission.{perm}"/>', text, count=1)
    if "OtaUpdateFileProvider" not in text:
        text, n = re.subn(r"(<application[^>]*>)", lambda m: m.group(1) + OTA_PROVIDER, text, count=1)
        if n != 1:
            sys.exit("AndroidManifest.xml has no <application> element")
    text, n = re.subn(r'android:label="[^"]*"', f'android:label="{NAME}"', text, count=1)
    if n != 1:
        sys.exit("AndroidManifest.xml has no android:label to set")
    return text


SIGNING_PROPS = """
val mnKeystoreProperties = Properties()
val mnKeystoreFile = rootProject.file("key.properties")
if (mnKeystoreFile.exists()) {
    FileInputStream(mnKeystoreFile).use { mnKeystoreProperties.load(it) }
}
"""

SIGNING_CONFIG = """
    signingConfigs {
        create("mnRelease") {
            if (mnKeystoreFile.exists()) {
                keyAlias = mnKeystoreProperties.getProperty("keyAlias")
                keyPassword = mnKeystoreProperties.getProperty("keyPassword")
                storeFile = file(mnKeystoreProperties.getProperty("storeFile"))
                storePassword = mnKeystoreProperties.getProperty("storePassword")
            }
        }
    }
"""


def android_gradle(text):
    """Desugaring (notifications), the full version label, and the permanent signing key when CI has it."""
    if "isCoreLibraryDesugaringEnabled" not in text:
        text, n = re.subn(r"(compileOptions\s*\{)", r"\1\n        isCoreLibraryDesugaringEnabled = true", text, count=1)
        if n != 1:
            sys.exit("android/app/build.gradle.kts has no compileOptions block")
    if "desugar_jdk_libs" not in text:
        text = text.rstrip() + '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    label = app_label()
    text, n = re.subn(r"versionName\s*=\s*flutter\.versionName", f'versionName = "{label}"', text)
    if n == 0 and f'versionName = "{label}"' not in text:
        sys.exit("android/app/build.gradle.kts has no versionName")
    if "mnRelease" in text:
        return text
    m = re.search(r"^plugins\s*\{.*?^\}\s*$", text, re.S | re.M)
    if not m:
        sys.exit("android/app/build.gradle.kts has no plugins block")
    text = text[:m.end()] + "\n" + SIGNING_PROPS + text[m.end():]
    text = "import java.io.FileInputStream\nimport java.util.Properties\n\n" + text
    text, n = re.subn(r"^android\s*\{\s*$", "android {" + SIGNING_CONFIG.rstrip("\n"), text, count=1, flags=re.M)
    if n != 1:
        sys.exit("android/app/build.gradle.kts has no android block")
    text, n = re.subn(
        r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
        'signingConfig = if (mnKeystoreFile.exists()) signingConfigs.getByName("mnRelease") else signingConfigs.getByName("debug")',
        text, count=1)
    if n != 1:
        sys.exit("android/app/build.gradle.kts release buildType has no debug signingConfig to replace")
    return text


def android():
    edit("android/app/src/main/AndroidManifest.xml", android_manifest)
    edit("android/app/build.gradle.kts", android_gradle)
    res = ROOT / "android/app/src/main/res"
    (res / "xml").mkdir(parents=True, exist_ok=True)
    (res / "xml/ota_filepaths.xml").write_text(OTA_PATHS, encoding="utf-8")
    # Small white notification icon (+ keep it from resource shrinking).
    badge = Image.open(BRAND / "notification-96.png").convert("RGBA")
    for density, size in {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}.items():
        d = res / f"drawable-{density}"
        d.mkdir(parents=True, exist_ok=True)
        badge.resize((size, size), Image.Resampling.LANCZOS).save(d / "ic_stat_movienight.png")
    (res / "raw").mkdir(parents=True, exist_ok=True)
    (res / "raw/keep.xml").write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/ic_stat_movienight" />\n', encoding="utf-8")


# ---- iOS ----
def ios_plist(text):
    for key in ("CFBundleDisplayName", "CFBundleName"):
        text, n = re.subn(rf"(<key>{key}</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{NAME}\g<2>", text, count=1)
        if n != 1:
            sys.exit(f"Info.plist has no {key}")
    label = app_label()
    text = re.sub(r"(<key>CFBundleShortVersionString</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{label}\g<2>", text, count=1)
    if "UIBackgroundModes" not in text:
        text = text.replace("</dict>\n</plist>", "\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>fetch</string>\n\t</array>\n</dict>\n</plist>", 1)
    return text


def ios():
    edit("ios/Runner/Info.plist", ios_plist)


# ---- Icons ----
def icons():
    rounded = Image.open(BRAND / "icon-1024.png").convert("RGBA")
    square = Image.open(BRAND / "square-1024.png").convert("RGB")
    foreground = Image.open(BRAND / "adaptive-foreground-432.png").convert("RGBA")
    res = ROOT / "android/app/src/main/res"
    for density, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        out = res / f"mipmap-{density}/ic_launcher.png"
        if out.parent.exists():
            rounded.resize((size, size), Image.Resampling.LANCZOS).save(out)
            fg = round(size * 108 / 48)
            foreground.resize((fg, fg), Image.Resampling.LANCZOS).save(res / f"mipmap-{density}/ic_launcher_foreground.png")
    if res.exists():
        (res / "mipmap-anydpi-v26").mkdir(parents=True, exist_ok=True)
        (res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            '</adaptive-icon>\n', encoding="utf-8")
        (res / "values").mkdir(parents=True, exist_ok=True)
        (res / "values/ic_launcher_background.xml").write_text(
            f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">{BG}</color>\n</resources>\n', encoding="utf-8")
    p = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    if p.exists():
        for png in p.glob("*.png"):
            square.resize(Image.open(png).size, Image.Resampling.LANCZOS).save(png)


def main():
    targets = sys.argv[1:] or ["android", "ios"]
    for t in targets:
        if t == "android" and (ROOT / "android").exists():
            android()
        if t == "ios" and (ROOT / "ios").exists():
            ios()
    icons()
    print("Branded:", ", ".join(targets), "as", NAME, app_label())


if __name__ == "__main__":
    main()
