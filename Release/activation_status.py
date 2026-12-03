#!/usr/bin/env python3
import argparse
import json
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

COMMON_REQUIREMENTS = {
    "app_store_connect_app": "Create the App Store Connect app, configure its Apple app ID and store URL, and verify agreements",
    "agreements_tax_banking": "Verify App Store Connect agreements, tax, and banking setup",
    "support_privacy_live": "Verify the public support and privacy URLs over HTTPS",
    "in_app_products": "Register, configure, and review every App Store Connect in-app purchase product",
    "store_metadata": "Review accurate App Store metadata, privacy answers, age rating, and release notes",
}

RUNTIME_REQUIREMENTS = {
    "FieldReport": {
        "physical_report_flow": "Run project/finding/photo/PDF flows on a physical device",
        "whisper_transcription": "Download a real Whisper model and transcribe recorded audio",
        "share_accounting": "Verify share completion and free-export accounting in the system share sheet",
        "storekit_sandbox": "Complete and restore each StoreKit product in Sandbox",
        "screenshots": "Capture and review App Store screenshots from the running app",
    },
    "BarbellLedger": {
        "fitnotes_import": "Import a real FitNotes export, including same-day and incremental files",
        "physical_workout_flow": "Verify active-workout persistence, rest notifications, charts, and progression on device",
        "training_brief": "Generate a Training Brief from real history and verify the computed fallback on an unsupported device",
        "storekit_sandbox": "Complete and restore each StoreKit product in Sandbox",
        "screenshots": "Capture and review App Store screenshots from the running app",
    },
    "DocKeeper": {
        "physical_scan_ocr": "Scan and OCR a real multi-page document on a physical device",
        "draft_delete_rollback": "Verify draft preview/cancel and deletion rollback without file loss",
        "paperless_server": "Upload a PDF to a real Paperless-ngx test server",
        "notifications_storekit": "Verify expiry notifications and StoreKit Sandbox purchase restoration",
        "screenshots": "Capture and review App Store screenshots from the running app",
    },
    "Lanternfold": {
        "physical_gameplay": "Play a daily garden, a Journey garden, and a hint-assisted solve on a physical device",
        "accessibility": "Verify VoiceOver cell actions and the largest Dynamic Type size on device",
        "storekit_sandbox": "Complete and restore the Full Garden purchase in Sandbox",
        "screenshots": "Capture and review App Store screenshots from the running app",
    },
    "MothAndTide": {
        "physical_gameplay": "Clear harbors 1, 2 and 9, a dead-letter route, and a branch choice on a physical device with the network off",
        "accessibility": "Verify VoiceOver board cell actions and the largest Dynamic Type size on device",
        "offline_audio_voice": "Verify music, sound effects, bundled English voice and on-device voice fallback on device, including silent mode",
        "screenshots": "Capture and review App Store screenshots from the running app",
    },
}


def requirements(app_name):
    return {**COMMON_REQUIREMENTS, **RUNTIME_REQUIREMENTS[app_name]}


def check_evidence(record, app_name, check_id, description):
    evidence_path = f"Release/readiness.json:apps.{app_name}.checks.{check_id}"
    if not isinstance(record, dict) or record.get("verified") is not True:
        return f"Pending: {description}; record evidence at {evidence_path}"
    if not isinstance(record.get("evidence"), str) or not record["evidence"].strip():
        return f"Missing evidence: {description}; add a concrete artifact or observation at {evidence_path}"
    verified_at = record.get("verified_at")
    try:
        parsed = datetime.fromisoformat(verified_at.replace("Z", "+00:00"))
        if parsed.tzinfo is None:
            raise ValueError("timezone required")
    except (AttributeError, ValueError):
        return f"Invalid verified_at: {description}; use an ISO 8601 timestamp with a timezone at {evidence_path}"
    return None


def app_status(app, readiness):
    blockers = []
    if not app.get("app_store_url"):
        blockers.append("Configure the real App Store URL in Release/apps.json")
    if not app.get("support_url"):
        blockers.append("Configure support_url in Release/apps.json")
    if not app.get("privacy_url"):
        blockers.append("Configure privacy_url in Release/apps.json")
    records = readiness.get("apps", {}).get(app["name"], {}).get("checks", {})
    for check_id, description in requirements(app["name"]).items():
        blocker = check_evidence(records.get(check_id), app["name"], check_id, description)
        if blocker:
            blockers.append(blocker)
    return {"app": app["name"], "ready": not blockers, "blockers": blockers}


def main():
    parser = argparse.ArgumentParser(description="Report evidence-backed App Store release readiness")
    parser.add_argument("--app", help="Only report one app")
    args = parser.parse_args()
    config = json.loads((ROOT / "Release" / "apps.json").read_text(encoding="utf-8"))
    readiness = json.loads((ROOT / "Release" / "readiness.json").read_text(encoding="utf-8"))
    if readiness.get("schema_version") != 1:
        raise ValueError("Unsupported Release/readiness.json schema")
    apps = config["apps"]
    if args.app:
        apps = [app for app in apps if app["name"] == args.app]
        if not apps:
            parser.error(f"unknown app: {args.app}")
    statuses = [app_status(app, readiness) for app in apps]
    report = {
        "ready": all(app["ready"] for app in statuses),
        "report_scope": "Static configuration plus recorded evidence; this command performs no external actions and does not independently validate evidence",
        "apps": statuses,
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0 if report["ready"] else 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"error: {error}", file=sys.stderr)
        sys.exit(1)
