#!/usr/bin/env python3
"""App Store Connect release automation for MemoApp.

Usage:
  scripts/release.py status    # show versions, builds and review submissions
  scripts/release.py upload    # archive the current version/build (from project.pbxproj) and upload it
  scripts/release.py submit    # create the version, set release notes, attach the build, submit for review
  scripts/release.py release   # upload, then submit

Options:
  --version X.Y / --build N    override the values read from project.pbxproj
  --no-submit                  (submit/release) prepare everything but do not press "submit for review"
  --manual-release             release manually after approval instead of automatically

Configuration lives outside the repo (never commit it):
  ~/Development/App Store Connect API/config.env   (override with ASC_CONFIG=/path/to/config.env)
    ASC_ISSUER_ID=...
    ASC_KEY_ID=...
    ASC_KEY_FILE=AuthKey_XXXXXXXXXX.p8   (in the same folder)

Release notes: scripts/release_notes/<locale>.txt (e.g. ja.txt). One file per App Store locale.
Requires only Python 3.9+, openssl and xcodebuild. No third-party packages.
"""

import argparse
import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional

REPO = Path(__file__).resolve().parent.parent
PBXPROJ = REPO / "MemoApp.xcodeproj" / "project.pbxproj"
NOTES_DIR = REPO / "scripts" / "release_notes"
SCHEME = "MemoApp"
BUNDLE_ID = "com.widgetfriendlymemo.app"
TEAM_ID = "36JL55BFCS"
API = "https://api.appstoreconnect.apple.com/v1"
DEFAULT_CONFIG = Path.home() / "Development" / "App Store Connect API" / "config.env"


# ---------------------------------------------------------------- config / auth

def load_config() -> Dict[str, str]:
    path = Path(os.environ.get("ASC_CONFIG", DEFAULT_CONFIG))
    if not path.exists():
        sys.exit(f"config not found: {path}")
    cfg: Dict[str, str] = {}
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        cfg[key.strip()] = value.strip().strip('"').strip("'")
    for key in ("ASC_ISSUER_ID", "ASC_KEY_ID", "ASC_KEY_FILE"):
        if not cfg.get(key):
            sys.exit(f"{key} is empty in {path}")
    key_path = Path(cfg["ASC_KEY_FILE"])
    if not key_path.is_absolute():
        key_path = path.parent / key_path
    if not key_path.exists():
        sys.exit(f"key file not found: {key_path}")
    cfg["ASC_KEY_PATH"] = str(key_path)
    return cfg


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def _der_to_raw_signature(der: bytes) -> bytes:
    """Convert an ASN.1 DER ECDSA signature (from openssl) to the 64-byte r||s form JWT needs."""
    assert der[0] == 0x30
    idx = 2
    parts = []
    for _ in range(2):
        assert der[idx] == 0x02
        length = der[idx + 1]
        value = der[idx + 2: idx + 2 + length]
        parts.append(value.lstrip(b"\x00").rjust(32, b"\x00"))
        idx += 2 + length
    return b"".join(parts)


_token_cache: Dict[str, Any] = {}


def token(cfg: Dict[str, str]) -> str:
    now = int(time.time())
    if _token_cache.get("exp", 0) - 60 > now:
        return _token_cache["token"]
    header = _b64url(json.dumps({"alg": "ES256", "kid": cfg["ASC_KEY_ID"], "typ": "JWT"}).encode())
    exp = now + 19 * 60
    payload = _b64url(json.dumps({
        "iss": cfg["ASC_ISSUER_ID"], "iat": now, "exp": exp, "aud": "appstoreconnect-v1",
    }).encode())
    signing_input = f"{header}.{payload}".encode()
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", cfg["ASC_KEY_PATH"]],
        input=signing_input, capture_output=True, check=True,
    ).stdout
    jwt = f"{header}.{payload}.{_b64url(_der_to_raw_signature(der))}"
    _token_cache.update(token=jwt, exp=exp)
    return jwt


class ASC:
    def __init__(self, cfg: Dict[str, str]):
        self.cfg = cfg

    def call(self, method: str, path: str, body: Optional[dict] = None, params: Optional[dict] = None) -> dict:
        url = path if path.startswith("http") else API + path
        if params:
            url += ("&" if "?" in url else "?") + urllib.parse.urlencode(params)
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Authorization", f"Bearer {token(self.cfg)}")
        if data is not None:
            req.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(req) as resp:
                raw = resp.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            detail = e.read().decode(errors="replace")
            sys.exit(f"API {method} {path} failed: HTTP {e.code}\n{detail}")

    def get(self, path: str, **params: Any) -> dict:
        return self.call("GET", path, params=params)

    def post(self, path: str, body: dict) -> dict:
        return self.call("POST", path, body=body)

    def patch(self, path: str, body: dict) -> dict:
        return self.call("PATCH", path, body=body)


# ---------------------------------------------------------------- project info

def project_version() -> Dict[str, str]:
    text = PBXPROJ.read_text()
    versions = set(re.findall(r"MARKETING_VERSION = ([^;]+);", text))
    builds = set(re.findall(r"CURRENT_PROJECT_VERSION = ([^;]+);", text))
    if len(versions) != 1 or len(builds) != 1:
        sys.exit(f"inconsistent versions in project.pbxproj: {versions} / {builds}")
    return {"version": versions.pop().strip(), "build": builds.pop().strip()}


def release_notes() -> Dict[str, str]:
    notes = {}
    if NOTES_DIR.exists():
        for file in sorted(NOTES_DIR.glob("*.txt")):
            text = file.read_text().strip()
            if text:
                notes[file.stem] = text
    return notes


# ---------------------------------------------------------------- steps

def log(msg: str) -> None:
    print(f"▶ {msg}", flush=True)


def find_app(asc: ASC) -> dict:
    apps = asc.get("/apps", **{"filter[bundleId]": BUNDLE_ID})["data"]
    if not apps:
        sys.exit(f"app {BUNDLE_ID} not found in App Store Connect")
    return apps[0]


def find_version(asc: ASC, app_id: str, version: str) -> Optional[dict]:
    data = asc.get(f"/apps/{app_id}/appStoreVersions",
                   **{"filter[versionString]": version, "filter[platform]": "IOS"})["data"]
    return data[0] if data else None


def ensure_version(asc: ASC, app_id: str, version: str, manual_release: bool) -> dict:
    existing = find_version(asc, app_id, version)
    release_type = "MANUAL" if manual_release else "AFTER_APPROVAL"
    if existing:
        state = existing["attributes"].get("appVersionState") or existing["attributes"].get("appStoreState")
        log(f"version {version} exists (state {state})")
        if state in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"):
            asc.patch(f"/appStoreVersions/{existing['id']}", {
                "data": {"type": "appStoreVersions", "id": existing["id"],
                         "attributes": {"releaseType": release_type}}})
        return existing
    log(f"creating version {version}")
    return asc.post("/appStoreVersions", {
        "data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "IOS", "versionString": version, "releaseType": release_type},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
        }})["data"]


def set_release_notes(asc: ASC, version_id: str, notes: Dict[str, str]) -> None:
    if not notes:
        log("no release notes found in scripts/release_notes, skipping")
        return
    existing = {loc["attributes"]["locale"]: loc
                for loc in asc.get(f"/appStoreVersions/{version_id}/appStoreVersionLocalizations")["data"]}
    for locale, text in notes.items():
        if locale in existing:
            asc.patch(f"/appStoreVersionLocalizations/{existing[locale]['id']}", {
                "data": {"type": "appStoreVersionLocalizations", "id": existing[locale]["id"],
                         "attributes": {"whatsNew": text}}})
        else:
            asc.post("/appStoreVersionLocalizations", {
                "data": {"type": "appStoreVersionLocalizations",
                         "attributes": {"locale": locale, "whatsNew": text},
                         "relationships": {"appStoreVersion": {
                             "data": {"type": "appStoreVersions", "id": version_id}}}}})
        log(f"release notes set for {locale}")


def wait_for_build(asc: ASC, app_id: str, version: str, build: str, timeout_min: int = 60) -> dict:
    deadline = time.time() + timeout_min * 60
    while True:
        data = asc.get("/builds", **{
            "filter[app]": app_id, "filter[preReleaseVersion.version]": version,
            "filter[version]": build, "sort": "-uploadedDate", "limit": 1})["data"]
        if data:
            state = data[0]["attributes"]["processingState"]
            if state == "VALID":
                log(f"build {version} ({build}) is processed")
                return data[0]
            if state in ("FAILED", "INVALID"):
                sys.exit(f"build {version} ({build}) processing ended in state {state}")
            log(f"build {version} ({build}) is {state}, waiting...")
        else:
            log(f"build {version} ({build}) not visible yet, waiting...")
        if time.time() > deadline:
            sys.exit("timed out waiting for build processing")
        time.sleep(30)


def set_export_compliance(asc: ASC, build_item: dict) -> None:
    if build_item["attributes"].get("usesNonExemptEncryption") is None:
        asc.patch(f"/builds/{build_item['id']}", {
            "data": {"type": "builds", "id": build_item["id"],
                     "attributes": {"usesNonExemptEncryption": False}}})
        log("export compliance set: no non-exempt encryption")


def attach_build(asc: ASC, version_id: str, build_id: str) -> None:
    asc.patch(f"/appStoreVersions/{version_id}/relationships/build",
              {"data": {"type": "builds", "id": build_id}})
    log("build attached to version")


def submit_for_review(asc: ASC, app_id: str, version_id: str) -> None:
    open_states = "READY_FOR_REVIEW,WAITING_FOR_REVIEW,IN_REVIEW,UNRESOLVED_ISSUES"
    existing = asc.get(f"/apps/{app_id}/reviewSubmissions",
                       **{"filter[platform]": "IOS", "filter[state]": open_states})["data"]
    if existing:
        submission = existing[0]
        state = submission["attributes"]["state"]
        if state != "READY_FOR_REVIEW":
            log(f"a review submission already exists in state {state}; nothing to do")
            return
        log("reusing existing review submission")
    else:
        submission = asc.post("/reviewSubmissions", {
            "data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                     "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        log("review submission created")

    items = asc.get(f"/reviewSubmissions/{submission['id']}/items", include="appStoreVersion")["data"]
    already = any(
        (item.get("relationships", {}).get("appStoreVersion", {}).get("data") or {}).get("id") == version_id
        for item in items)
    if not already:
        asc.post("/reviewSubmissionItems", {
            "data": {"type": "reviewSubmissionItems",
                     "relationships": {
                         "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": submission["id"]}},
                         "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}}}})
        log("version added to review submission")

    asc.patch(f"/reviewSubmissions/{submission['id']}", {
        "data": {"type": "reviewSubmissions", "id": submission["id"], "attributes": {"submitted": True}}})
    log("submitted for review")


# ---------------------------------------------------------------- commands

def cmd_status(asc: ASC, args: argparse.Namespace) -> None:
    app = find_app(asc)
    print(f"App: {app['attributes']['name']} ({app['id']})  project: "
          f"{project_version()['version']} ({project_version()['build']})")
    print("\nVersions:")
    for v in asc.get(f"/apps/{app['id']}/appStoreVersions", limit=5)["data"]:
        a = v["attributes"]
        print(f"  {a['versionString']:8} {a.get('appVersionState') or a.get('appStoreState')}  "
              f"release={a.get('releaseType')}")
    print("\nBuilds:")
    builds = asc.get("/builds", **{"filter[app]": app["id"], "sort": "-uploadedDate", "limit": 5,
                                   "include": "preReleaseVersion"})
    pre = {i["id"]: i["attributes"]["version"] for i in builds.get("included", [])}
    for b in builds["data"]:
        a = b["attributes"]
        ver = pre.get((b["relationships"]["preReleaseVersion"]["data"] or {}).get("id"), "?")
        print(f"  {ver} ({a['version']})  {a['processingState']}  "
              f"encryption={a.get('usesNonExemptEncryption')}  uploaded={a.get('uploadedDate')}")
    print("\nReview submissions:")
    subs = asc.get(f"/apps/{app['id']}/reviewSubmissions", limit=5)["data"]
    if not subs:
        print("  (none)")
    for s in subs:
        a = s["attributes"]
        print(f"  {a['state']}  submitted={a.get('submittedDate')}")


def cmd_upload(asc: ASC, args: argparse.Namespace) -> None:
    ver = args.version or project_version()["version"]
    build = args.build or project_version()["build"]
    log(f"archiving {ver} ({build})")
    with tempfile.TemporaryDirectory(prefix="memoapp-release-") as tmp:
        archive = Path(tmp) / "MemoApp.xcarchive"
        options = Path(tmp) / "ExportOptions.plist"
        options.write_text(f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>{TEAM_ID}</string>
  <key>uploadSymbols</key><true/>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
""")
        auth = ["-authenticationKeyPath", asc.cfg["ASC_KEY_PATH"],
                "-authenticationKeyID", asc.cfg["ASC_KEY_ID"],
                "-authenticationKeyIssuerID", asc.cfg["ASC_ISSUER_ID"]]
        run([
            "xcodebuild", "archive", "-project", str(PBXPROJ.parent), "-scheme", SCHEME,
            "-configuration", "Release", "-destination", "generic/platform=iOS",
            "-archivePath", str(archive), "-allowProvisioningUpdates", *auth,
            f"MARKETING_VERSION={ver}", f"CURRENT_PROJECT_VERSION={build}",
        ], "ARCHIVE SUCCEEDED")
        log("uploading to App Store Connect")
        run([
            "xcodebuild", "-exportArchive", "-archivePath", str(archive),
            "-exportOptionsPlist", str(options), "-exportPath", str(Path(tmp) / "export"),
            "-allowProvisioningUpdates", *auth,
        ], "EXPORT SUCCEEDED")
    log(f"uploaded {ver} ({build})")


def run(cmd: List[str], success_marker: str) -> None:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    output = proc.stdout + proc.stderr
    if proc.returncode != 0 or success_marker not in output:
        errors = [l for l in output.splitlines() if "error:" in l or "error " in l.lower()][-15:]
        sys.exit("xcodebuild failed:\n" + "\n".join(errors or output.splitlines()[-30:]))


def cmd_submit(asc: ASC, args: argparse.Namespace) -> None:
    ver = args.version or project_version()["version"]
    build = args.build or project_version()["build"]
    app = find_app(asc)
    version = ensure_version(asc, app["id"], ver, args.manual_release)
    set_release_notes(asc, version["id"], release_notes())
    build_item = wait_for_build(asc, app["id"], ver, build)
    set_export_compliance(asc, build_item)
    attach_build(asc, version["id"], build_item["id"])
    if args.no_submit:
        log("prepared; not submitting (--no-submit)")
        return
    submit_for_review(asc, app["id"], version["id"])
    log(f"done: {ver} ({build}) is waiting for review; it will "
        f"{'need a manual release' if args.manual_release else 'go live automatically after approval'}")


def cmd_release(asc: ASC, args: argparse.Namespace) -> None:
    cmd_upload(asc, args)
    cmd_submit(asc, args)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=["status", "upload", "submit", "release"])
    parser.add_argument("--version")
    parser.add_argument("--build")
    parser.add_argument("--no-submit", action="store_true")
    parser.add_argument("--manual-release", action="store_true")
    args = parser.parse_args()
    asc = ASC(load_config())
    {"status": cmd_status, "upload": cmd_upload, "submit": cmd_submit, "release": cmd_release}[args.command](asc, args)


if __name__ == "__main__":
    main()
