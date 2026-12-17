#!/opt/homebrew/bin/python3
"""Encrypted Dev Previews snapshots. Run as a per-user LaunchAgent."""
from datetime import datetime, timezone
from pathlib import Path
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
import shutil
import tempfile
import time

SUPPORT = Path.home() / "Library/Application Support/Dev Previews Mac"
BASE = SUPPORT / "Backup"
CLOUD = Path.home() / "Library/Mobile Documents/com~apple~CloudDocs/Dev Previews Mac Backups"
HISTORY = BASE / "History"
AGE = "/opt/homebrew/bin/age"
KEEP = 90
NAME = re.compile(r"registry-\d{8}T\d{12}Z\.age")


def run(*args, data=None):
    return subprocess.run(args, input=data, capture_output=True, check=True, timeout=60).stdout


def atomic(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        try:
            tmp.write(data)
            tmp.flush()
            os.fsync(tmp.fileno())
            tmp.close()
            os.replace(tmp.name, path)
        finally:
            Path(tmp.name).unlink(missing_ok=True)


def snapshots(folder):
    return sorted(p for p in folder.iterdir() if NAME.fullmatch(p.name) and not p.is_symlink())


def prune(folder):
    for file in snapshots(folder)[:-KEEP]:
        file.unlink()
        if folder == CLOUD:
            file.with_suffix(".verified").unlink(missing_ok=True)


def validate(bundle):
    projects = json.loads(bundle["projects.json"])
    if bundle["version"] != 1 or not isinstance(projects, list) or not projects:
        raise ValueError("Invalid registry")
    ports = set()
    for project in projects:
        port = int(project["port"])
        if not 0 < port < 65536 or port in ports or not all(
            project.get(key) for key in ("name", "directory", "volume", "command")
        ):
            raise ValueError("Invalid project")
        ports.add(port)
    if not isinstance(bundle["serve"], dict) or not set(bundle["enabledPorts"]) <= ports:
        raise ValueError("Invalid host settings")
    return len(projects)


def capture():
    registry = SUPPORT / "projects.json"
    raw = registry.read_text()
    status = json.loads(run(SUPPORT / "previewctl", "status"))
    cli = shutil.which("tailscale", path="/opt/homebrew/bin:/usr/local/bin:/usr/bin")
    if not cli:
        raise RuntimeError("Tailscale CLI unavailable")
    serve = json.loads(run(cli, "serve", "status", "--json"))
    if registry.read_text() != raw:
        raise RuntimeError("Registry changed during capture")
    bundle = {"version": 1, "projects.json": raw, "serve": serve,
              "enabledPorts": sorted(row["port"] for row in status if row["enabled"])}
    validate(bundle)
    return json.dumps(bundle, sort_keys=True).encode()


def backup():
    data = capture()
    recipient = BASE / "recipient.txt"
    digest = hashlib.sha256(recipient.read_bytes() + data).hexdigest()
    state = BASE / "last.json"
    previous = json.loads(state.read_text()) if state.exists() else {}
    name = previous.get("name", "")
    if not (NAME.fullmatch(name) and previous.get("digest") == digest and (CLOUD / name).is_file()):
        encrypted = run(AGE, "-R", recipient, data=data)
        name = datetime.now(timezone.utc).strftime("registry-%Y%m%dT%H%M%S%fZ.age")
        atomic(CLOUD / name, encrypted)
        prune(CLOUD)
        print("Encrypted", name)
    # Refresh the health check time even when nothing needed a new snapshot.
    raw = json.loads(data)["projects.json"]
    atomic(state, json.dumps(dict(name=name, digest=digest, count=len(json.loads(raw)),
                                  registryHash=hashlib.sha256(raw.encode()).hexdigest())).encode())


def status():
    # Never run a backup or open the encrypted payload on a menu refresh.
    state = BASE / "last.json"
    failed = (BASE / "backup.error").exists()
    if not state.is_file():
        return {"state": "failed" if failed else "waiting"}
    info = json.loads(state.read_text())
    name = info["name"]
    if not NAME.fullmatch(name):
        raise ValueError("Invalid snapshot name")
    stamp = datetime.strptime(name, "registry-%Y%m%dT%H%M%S%fZ.age").replace(tzinfo=timezone.utc)
    file = CLOUD / name
    if failed:
        result = "failed"
    elif not file.is_file():
        result = "missing"
    elif time.time() - state.stat().st_mtime > 7200:
        result = "overdue"
    elif info["registryHash"] != hashlib.sha256((SUPPORT / "projects.json").read_text().encode()).hexdigest():
        result = "changed"
    elif file.with_suffix(".verified").is_file():
        result = "verified"
    else:
        result = "pending"
    return {"state": result, "timestamp": stamp.timestamp(), "count": info["count"]}


def decode(data):
    bundle = json.loads(run(AGE, "-d", "-i", BASE / "recovery.key", data=data))
    validate(bundle)
    return bundle


def download(file):
    # launchd jobs may not implicitly materialize iCloud placeholders.
    if file.stat().st_flags & 0x40000000:  # SF_DATALESS
        run("/usr/bin/osascript", "-l", "JavaScript", "-e",
            "function run(args) { ObjC.import('Foundation'); "
            "$.NSFileManager.defaultManager.startDownloadingUbiquitousItemAtURLError("
            "$.NSURL.fileURLWithPath(args[0]), null); }", str(file))
    for delay in (1, 2, 4, 8, 16):
        try:
            return file.read_bytes()
        except OSError:
            time.sleep(delay)
    return file.read_bytes()


def archive():
    HISTORY.mkdir(mode=0o700, exist_ok=True)
    files = snapshots(CLOUD)
    if not files:
        raise RuntimeError("No cloud snapshots")
    for file in reversed(files[-KEEP:]):
        local = HISTORY / file.name
        if local.exists():
            continue
        data = download(file)
        decode(data)
        atomic(local, data)
        print("Verified and archived", file.name)
    prune(HISTORY)
    # An empty receipt syncs back to the host. Do not rewrite it on every
    # directory event, as the archive agent watches this folder itself.
    latest = files[-1]
    receipt = latest.with_suffix(".verified")
    if not receipt.exists():
        decode((HISTORY / latest.name).read_bytes())
        atomic(receipt, b"")


def restore(file, destination):
    bundle = decode(file.read_bytes())
    destination.mkdir(mode=0o700)  # Never overwrite a live registry.
    atomic(destination / "projects.json", bundle["projects.json"].encode())
    for field in ("enabledPorts", "serve"):
        atomic(destination / (field + ".json"), json.dumps(bundle[field], indent=2).encode())
    print("Restored", validate(bundle), "registrations into", destination)


def main():
    os.umask(0o077)
    if len(sys.argv) == 4 and sys.argv[1] == "restore":
        restore(Path(sys.argv[2]), Path(sys.argv[3]))
        return
    role = sys.argv[1]
    if role == "status":
        try:
            print(json.dumps(status()))
        except (OSError, ValueError, KeyError, TypeError):
            print('{"state":"unavailable"}')
        return
    task = {"backup": backup, "archive": archive}[role]
    with (BASE / (role + ".lock")).open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        marker = BASE / (role + ".error")
        try:
            task()
            marker.unlink(missing_ok=True)
        except Exception as error:
            # Keep secrets and command output out of logs and notifications.
            print(datetime.now(timezone.utc), role, type(error).__name__, getattr(error, "errno", None), file=sys.stderr)
            if not marker.exists():
                subprocess.run(["/usr/bin/osascript", "-e",
                                f'display notification "Registry {role} failed. Check Dev Previews logs." with title "Dev Previews"'],
                               timeout=20, check=False)
            atomic(marker, type(error).__name__.encode())
            sys.exit(1)


if __name__ == "__main__":
    main()
