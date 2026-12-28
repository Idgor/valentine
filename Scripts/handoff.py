#!/usr/bin/env python3
"""Check the exact Git index or a commit before sharing Parla."""
import argparse
import hashlib
import io
import json
import posixpath
import re
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
GUIDES = ("AGENTS.md", "README.md", "Docs/QA/README.md", "Docs/Handoff.md", "Docs/Product.md", "Docs/Backend.md",
          "Docs/Index.md", "Docs/Testing.md", "Docs/Economics.md", "Docs/StoreKit.md")
BLOCKED = re.compile(rb"\b(?:nk_|st_)[A-Za-z0-9_-]{30,}\b")
FORBIDDEN = {"NuanceDebugKey", "Smoke.swift", "Studio.swift", "line.wav", "api-key",
             "DerivedData", ".build", ".git", ".env"}
KEY = Path.home() / ".config/nuancelabs/api-key"


def git(*args, data=None):
    return subprocess.run(["git", *args], cwd=ROOT, input=data, stdout=subprocess.PIPE,
                          check=True).stdout


def git_files(ref):
    if ref:
        tree = git("rev-parse", "--verify", "--end-of-options", ref + "^{tree}").strip().decode()
        entries = git("ls-tree", "-r", "-z", tree)
    else:
        entries = git("ls-files", "--stage", "-z")

    objects = {}
    for entry in entries.split(b"\0"):
        if not entry:
            continue
        meta, name = entry.split(b"\t", 1)
        path = Path(name.decode())
        mode, second, third = meta.split()
        if mode not in (b"100644", b"100755") or (not ref and third != b"0"):
            raise SystemExit(f"Unexpected file type or unresolved Git conflict: {path}")
        if (FORBIDDEN.intersection(path.parts) or path.parts[0] == "Handoff"
                or any(part in {"xcuserdata", "__pycache__", ".DS_Store"}
                       or part.startswith((".env.", "Local."))
                       or part.endswith((".app", ".ipa", ".xcarchive", ".xcresult", ".p12",
                                         ".mobileprovision", ".p8", ".pem", ".key", ".zip"))
                       for part in path.parts)):
            raise SystemExit(f"Remove local file from Git: {path}")
        objects[path.as_posix()] = third if ref else second

    secret = KEY.read_bytes().strip() if KEY.is_file() else None
    batch = io.BytesIO(git("cat-file", "--batch", data=b"".join(oid + b"\n" for oid in objects.values())))
    files = {}
    for path, oid in objects.items():
        actual, kind, size = batch.readline().split()
        if actual != oid or kind != b"blob":
            raise SystemExit(f"Invalid Git object: {path}")
        data = batch.read(int(size))
        if batch.read(1) != b"\n":
            raise SystemExit(f"Truncated Git object: {path}")
        if (secret and secret in data) or BLOCKED.search(data):
            raise SystemExit(f"Check credential in {path}")
        files[path] = data
    return files


def verify(files):
    names = set(files)

    def read(path):
        if path not in names:
            raise SystemExit(f"Missing from Git: {path}")
        data = files[path]
        if not data:
            raise SystemExit(f"Empty file: {path}")
        return data

    for path in (".gitignore", "project.yml", "Scripts/check_build.py",
                 "Parla.xcodeproj/xcshareddata/xcschemes/Parla Preview.xcscheme", "Scripts/handoff.py", "Parla.xcodeproj/project.pbxproj", "Parla.xcodeproj/xcshareddata/xcschemes/Parla.xcscheme",
                 "Parla.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved",
                 "Parla/Minutes.swift", "Parla/TimeBalance.swift", "Parla/UI/Plus.swift",
                 "Parla/AppConfig.swift", "Parla/Network/Installation.swift", "Parla/UserState.swift", "Parla/ManagedUser.swift", "Parla/Network/UserAPI.swift",
                 "Parla/Network/BackendPreview.swift", "ParlaTests/UserTests.swift",
                 "Parla/UI/IntroPaywall.swift", "Parla/UI/ChatView.swift", "Parla/UI/MemoryView.swift",
                 "Parla/UI/VoiceCallView.swift", "Parla/Call/VoiceSession.swift", "Parla/Call/VoiceAgent.swift",
                 "Parla/Network/PersonalAPI.swift", "Parla/Personal.swift", "Parla/Push.swift", "Parla/GoogleService-Info.plist",
                 "ParlaTests/PersonalTests.swift", "ParlaTests/VoiceTests.swift", "StoreKit/Parla.entitlements",
                 "Parla/ParlaApp.swift", "ParlaUITests/PreviewTests.swift",
                 "ParlaTests/PlanTests.swift", "Docs/NuanceLabs/llms-full.txt", "Docs/Examples/README.md"):
        read(path)
    for clip in ("hello", "why", "talk", "bye"):
        read(f"Parla/Clips/{clip}.mp4")

    offers = {"com.nuance.week": "week", "com.nuance.30min": "30min"}
    billing = read("Parla/Network/Billing.swift")
    if b".subscriptionManagement" not in billing or b"Qonversion.shared().purchase" not in billing:
        raise SystemExit("Check Qonversion billing integration")
    for store_id, sdk_id in offers.items():
        for key in (store_id, sdk_id):
            if key.encode() not in read("Parla/TimeBalance.swift"):
                raise SystemExit("Check Qonversion product mapping")
    if any(product_id.encode() not in read("Docs/StoreKit.md") for product_id in offers):
        raise SystemExit("Update the handoff guide with all StoreKit product IDs")

    # Check only our own guides. Vendor files contain links relative to the live website.
    for path in GUIDES:
        for url in re.findall(r"\]\(([^ )]+)", read(path).decode()):
            parsed = urlparse(url)
            if parsed.scheme or not parsed.path:
                continue
            target = posixpath.normpath(posixpath.join(posixpath.dirname(path), parsed.path))
            if target not in names and not any(n.startswith(target + "/") for n in names):
                raise SystemExit(f"Broken handoff link in {path}: {url}")

    contract = json.loads(read("Docs/ParlaAPI.json"))
    endpoints = {
        "POST /v1/users", "GET /v1/users/{user_uuid}", "PUT /v1/users/{user_uuid}", "GET /v1/state",
        "POST /v1/calls", "POST /v1/voice-calls", "POST /v1/calls/{requestID}/finish",
        "GET /v1/chat/messages", "POST /v1/chat/messages", "DELETE /v1/chat/messages",
        "GET /v1/memories", "DELETE /v1/memories", "PATCH /v1/memories/{memoryID}", "DELETE /v1/memories/{memoryID}",
        "GET /v1/preferences", "PATCH /v1/preferences", "PUT /v1/devices/{deviceID}/push", "DELETE /v1/devices/{deviceID}/push",
    }
    documented = {f"{method.upper()} {path}" for path, methods in contract["paths"].items()
                  for method in methods if method in {"get", "post", "put", "patch", "delete", "head", "options", "trace"}}
    if (contract["openapi"] != "3.1.0" or documented != endpoints or
            any(f"`{endpoint}`" not in read("Docs/Backend.md").decode() for endpoint in endpoints)):
        raise SystemExit("Check ParlaAPI.json and Docs/Backend.md against the iOS user and account routes")
    for model in ("User", "UserCreate", "UserState", "CallRequest", "CallGrant", "VoiceGrant", "ChatSend",
                  "ChatPage", "ChatAnswer", "Memory", "MemoryUpdate", "Preferences", "PreferencesUpdate", "PushToken"):
        if not contract["components"]["schemas"][model].get("examples"):
            raise SystemExit(f"Missing Parla API example: {model}")

    manifest = read("Docs/SHA256SUMS").decode().splitlines()
    for line in manifest:
        digest, path = line.split("  ", 1)
        if hashlib.sha256(read("Docs/" + path)).hexdigest() != digest:
            raise SystemExit(f"Snapshot checksum failed: {path}")

    api = "Docs/NuanceLabs/"
    sitemap = ET.fromstring(read(api + "sitemap.xml"))
    pages = {(urlparse(node.text).path.strip("/") or "index") + ".md"
             for node in sitemap.findall(".//{*}loc")}
    index = set(re.findall(r"https://docs\.nuancelabs\.ai/([^\s)]+\.md)", read(api + "llms.txt").decode()))
    saved = {path[len(api):] for path in names if path.startswith(api) and path.endswith(".md")}
    if not pages or pages != index or pages != saved:
        raise SystemExit(f"Nuance page mismatch: {sorted((pages ^ index) | (pages ^ saved))}")
    guide = read("Docs/Index.md").decode()
    for page in pages:
        if f"(NuanceLabs/{page})" not in guide:
            raise SystemExit(f"Missing from Docs/Index.md: {page}")

    spec = json.loads(read(api + "openapi.json"))
    routes = {f"{method.upper()} {path}" for path, methods in spec["paths"].items()
              for method in methods if method in {"get", "post", "put", "patch", "delete", "head", "options", "trace"}}
    reference = set()
    for page in pages:
        if page.startswith("reference/api/"):
            reference.update(re.findall(r"^`([A-Z]+ /[^`]+)`", read(api + page).decode(), re.MULTILINE))
    if not routes or routes != reference:
        raise SystemExit(f"OpenAPI reference mismatch: {sorted(routes ^ reference)}")
    print(f"Verified {len(names)} files, {len(GUIDES)} guides, {len(manifest)} source checksums, "
          f"{len(pages)} Nuance pages, {len(routes)} Nuance operations, "
          f"{len(endpoints)} Parla operations and {len(offers)} Qonversion products.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--check", action="store_true", help="Check all files in the Git index (default)")
    source.add_argument("--ref", help="Check a commit, for example HEAD")
    args = parser.parse_args()
    verify(git_files(args.ref))


if __name__ == "__main__":
    main()
