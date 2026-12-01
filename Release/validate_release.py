#!/usr/bin/env python3
import argparse
import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]


def load_plist(path):
    with path.open("rb") as handle:
        value = plistlib.load(handle)
    if not isinstance(value, dict):
        raise ValueError("The plist root must be a dictionary")
    return value


def find_info_plist(app_dir, project_text):
    match = re.search(r"^\s*INFOPLIST_FILE:\s*(.+?)\s*$", project_text, re.MULTILINE)
    if match:
        configured = app_dir / match.group(1).strip().strip("\"'")
        return configured if configured.is_file() else None
    candidates = sorted(
        path for path in app_dir.rglob("Info.plist")
        if ".xcodeproj" not in path.parts and "DerivedData" not in path.parts
    )
    return candidates[0] if len(candidates) == 1 else None


def is_https_metadata_url(value, expected_path):
    if not isinstance(value, str) or not value.strip():
        return False
    parsed = urlparse(value)
    return parsed.scheme == "https" and bool(parsed.netloc) and parsed.path.endswith(expected_path)


def check_app(app):
    results = []

    def add(name, passed, detail):
        results.append({"check": name, "passed": bool(passed), "detail": detail})

    app_dir = ROOT / app["path"]
    project_file = app_dir / "project.yml"
    xcode_project = app_dir / f"{app['name']}.xcodeproj"
    sources = sorted(
        path for path in app_dir.rglob("*.swift")
        if ".xcodeproj" not in path.parts and "DerivedData" not in path.parts
    )
    add("project_spec", project_file.is_file(), str(project_file.relative_to(ROOT)))
    add("generated_project", xcode_project.is_dir(), str(xcode_project.relative_to(ROOT)))
    add("swift_sources", len(sources) >= 5, f"{len(sources)} Swift files")

    source_text = "\n".join(path.read_text(encoding="utf-8") for path in sources)
    project_text = project_file.read_text(encoding="utf-8") if project_file.exists() else ""
    info_plist_path = find_info_plist(app_dir, project_text)
    add(
        "info_plist",
        info_plist_path is not None,
        str(info_plist_path.relative_to(ROOT)) if info_plist_path else "Could not resolve INFOPLIST_FILE",
    )
    try:
        info_plist = load_plist(info_plist_path) if info_plist_path else {}
        add("info_plist_syntax", info_plist_path is not None, str(info_plist_path) if info_plist_path else "Missing")
    except Exception as error:
        info_plist = {}
        add("info_plist_syntax", False, f"{info_plist_path}: {error}")
    add("bundle_id", app["bundle_id"] in project_text, app["bundle_id"])
    deployment_ok = any(
        re.search(pattern, project_text) is not None
        for pattern in (
            r"IPHONEOS_DEPLOYMENT_TARGET[^\n]*17(?:\.0)?",
            r"deploymentTarget:\s*[\"']17(?:\.0)?[\"']",
            r"deploymentTarget:\s*\n\s*iOS:\s*[\"']17(?:\.0)?[\"']",
        )
    )
    add("deployment_target", deployment_ok, "iOS 17 minimum")

    for product_id in app["product_ids"]:
        add(f"product:{product_id}", product_id in source_text, "StoreKit product reference")
    for key in app["required_usage_keys"]:
        purpose = info_plist.get(key)
        passed = isinstance(purpose, str) and bool(purpose.strip())
        add(f"permission:{key}", passed, "A non-empty purpose string in the configured Info.plist is required")

    icon = app_dir / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "Contents.json"
    if not icon.exists():
        matches = list(app_dir.rglob("AppIcon.appiconset/Contents.json"))
        icon = matches[0] if matches else icon
    add("app_icon", icon.is_file(), str(icon))

    unfinished = []
    for path in sources:
        text = path.read_text(encoding="utf-8")
        for marker in ("TODO", "FIXME", "fatalError(\"Not implemented", "simulated transcription", "fake purchase"):
            if marker.lower() in text.lower():
                unfinished.append(f"{path.relative_to(ROOT)}:{marker}")
    add("no_placeholder_markers", not unfinished, ", ".join(unfinished) or "No blocked implementation markers")

    privacy_manifests = sorted(
        path for path in app_dir.rglob("PrivacyInfo.xcprivacy")
        if ".xcodeproj" not in path.parts and "DerivedData" not in path.parts
    )
    add(
        "privacy_manifest_present",
        bool(privacy_manifests),
        ", ".join(str(path.relative_to(ROOT)) for path in privacy_manifests) or "PrivacyInfo.xcprivacy is required",
    )
    privacy_data = []
    for manifest in privacy_manifests:
        try:
            manifest_data = load_plist(manifest)
            if not isinstance(manifest_data.get("NSPrivacyAccessedAPITypes", []), list):
                raise ValueError("NSPrivacyAccessedAPITypes must be an array")
            privacy_data.append(manifest_data)
            add("privacy_manifest_syntax", True, str(manifest.relative_to(ROOT)))
        except Exception as error:
            add("privacy_manifest_syntax", False, f"{manifest.relative_to(ROOT)}: {error}")
    if "UserDefaults" in source_text or "@AppStorage" in source_text:
        has_user_defaults_reason = any(
            api.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"
            and isinstance(api.get("NSPrivacyAccessedAPITypeReasons"), list)
            and "CA92.1" in api["NSPrivacyAccessedAPITypeReasons"]
            for manifest in privacy_data
            for api in manifest.get("NSPrivacyAccessedAPITypes", [])
            if isinstance(api, dict)
        )
        add(
            "privacy_user_defaults",
            has_user_defaults_reason,
            "UserDefaults/AppStorage requires an app-functionality privacy-manifest reason",
        )
    shared_file_keys = ("UIFileSharingEnabled", "LSSupportsOpeningDocumentsInPlace")
    sharing_enabled = any(info_plist.get(key) is True for key in shared_file_keys)
    add("no_unreviewed_file_sharing", not sharing_enabled, "Private app files must not be exposed through unreviewed device file sharing")

    slug = app["name"].lower()
    for kind, title in (("support", "Support"), ("privacy", "Privacy Policy")):
        metadata_key = f"{kind}_url"
        expected_filename = f"{kind}.html"
        metadata_value = app.get(metadata_key)
        add(
            f"{kind}_metadata",
            is_https_metadata_url(metadata_value, f"/{slug}/{expected_filename}"),
            f"{metadata_key} must be an HTTPS URL ending in /{slug}/{expected_filename}",
        )
        document_path = ROOT / "docs" / slug / expected_filename
        try:
            document_text = document_path.read_text(encoding="utf-8")
            expected_heading = f"<h1>{app['name']} {title}</h1>"
            passed = bool(document_text.strip()) and expected_heading in document_text
            detail = f"{document_path.relative_to(ROOT)} must be readable and contain {expected_heading}"
        except (OSError, UnicodeError) as error:
            passed = False
            detail = f"{document_path.relative_to(ROOT)}: {error}"
        add(f"{kind}_file", passed, detail)

    return {"app": app["name"], "passed": all(item["passed"] for item in results), "checks": results}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--require-xcode", action="store_true")
    parser.add_argument("--app", help="Only validate one app")
    args = parser.parse_args()
    config = json.loads((ROOT / "Release" / "apps.json").read_text(encoding="utf-8"))
    apps = config["apps"]
    if args.app:
        apps = [app for app in apps if app["name"] == args.app]
        if not apps:
            parser.error(f"unknown app: {args.app}")
    report = {
        "scope": "Local static checks only; Sandbox, App Store Connect, and live URLs are not verified",
        "apps": [check_app(app) for app in apps],
    }
    xcode_ok = False
    try:
        completed = subprocess.run(["xcodebuild", "-version"], capture_output=True, text=True, check=True)
        xcode_ok = "Xcode" in completed.stdout
        detail = completed.stdout.strip().replace("\n", "; ")
    except (OSError, subprocess.CalledProcessError) as error:
        detail = str(error)
    report["xcode"] = {"available": xcode_ok, "required": args.require_xcode, "detail": detail}
    report["passed"] = all(app["passed"] for app in report["apps"]) and (xcode_ok or not args.require_xcode)
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
