#!/usr/bin/env python3
"""Check an iOS .app's embedded configuration without logging credential values."""
import argparse
import plistlib
import subprocess
from pathlib import Path


def validate(info, environment):
    expected = "ParlaProductionSecret" if environment == "prod" else "ParlaStageSecret"
    other = "ParlaStageSecret" if environment == "prod" else "ParlaProductionSecret"
    if info.get("CFBundleIdentifier") != "com.nuance.chat":
        yield "Unexpected bundle identifier"
    if "audio" not in info.get("UIBackgroundModes", []):
        yield "Missing audio background mode"
    if other in info:
        yield f"Remove {other} from the {environment} build"
    for name in (expected, "QonversionProjectKey", "NSCameraUsageDescription", "NSMicrophoneUsageDescription"):
        value = info.get(name)
        if not isinstance(value, str) or not value.strip() or value.startswith(("REPLACE_", "$(", "${")):
            yield f"Missing or unresolved {name}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("--environment", choices=("stage", "prod"), required=True)
    parser.add_argument("--signed", action="store_true", help="Also check the distributed app's signature and APNs entitlement")
    args = parser.parse_args()
    with (args.app / "Info.plist").open("rb") as stream:
        problems = list(validate(plistlib.load(stream), args.environment))
    for clip in ("hello", "why", "talk", "bye"):
        if not (args.app / f"{clip}.mp4").is_file():
            problems.append(f"Missing clip {clip}")
    firebase = args.app / "GoogleService-Info.plist"
    if not firebase.is_file() or plistlib.loads(firebase.read_bytes()).get("BUNDLE_ID") != "com.nuance.chat":
        problems.append("Check GoogleService-Info.plist (Firebase)")
    if args.signed:
        subprocess.run(["codesign", "--verify", "--strict", str(args.app)], check=True)
        entitlements = subprocess.check_output(["codesign", "-d", "--entitlements", ":-", str(args.app)],
                                               stderr=subprocess.DEVNULL)
        actual = plistlib.loads(entitlements).get("aps-environment") if entitlements else None
        if actual != ("production" if args.environment == "prod" else "development"):
            problems.append("Check aps-environment in the signed app")
    if problems:
        raise SystemExit("\n".join(problems))
    print("Embedded configuration present. Test server authentication, purchases and push delivery separately.")


if __name__ == "__main__":
    main()
