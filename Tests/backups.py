"""Exercise retention, change detection and recovery with disposable keys only."""
from pathlib import Path
import json
import runpy
import subprocess
import tempfile
from unittest.mock import patch

module = runpy.run_path("host/registry-backup.py")
env = module["backup"].__globals__
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    cloud = root / "Cloud"
    history = root / "History"
    cloud.mkdir()
    key = root / "recovery.key"
    subprocess.run(["age-keygen", "-o", key], check=True, capture_output=True)
    (root / "recipient.txt").write_bytes(subprocess.check_output(["age-keygen", "-y", key]))
    raw = Path("projects.example.json").read_text()
    bundle = {"version": 1, "projects.json": raw, "serve": {}, "enabledPorts": []}
    with patch.dict(env, SUPPORT=root, BASE=root, CLOUD=cloud, HISTORY=history, KEEP=2,
                    capture=lambda: json.dumps(bundle).encode()):
        registry = root / "projects.json"
        registry.write_text(raw)
        status = module["status"]
        assert status()["state"] == "waiting"
        module["backup"]()
        assert status()["state"] == "pending"
        module["archive"]()
        assert status()["state"] == "verified" and status()["count"] == 1
        registry.write_text(raw + " ")
        assert status()["state"] == "changed"
        registry.write_text(raw)
        with patch("time.time", return_value=(root / "last.json").stat().st_mtime + 7300):
            assert status()["state"] == "overdue"
        (root / "backup.error").touch()
        assert status()["state"] == "failed"
        (root / "backup.error").unlink()

        def save():
            module["backup"]()
            module["archive"]()

        save()
        save()
        assert len(list(cloud.glob("*.age"))) == 1
        bundle["enabledPorts"] = [4301]
        save()
        bundle["serve"] = {"Web": {}}
        save()
        assert len(list(cloud.glob("*.age"))) == len(list(history.iterdir())) == 2
        latest = sorted(history.iterdir())[-1]
        assert raw.encode() not in latest.read_bytes()
        for path in cloud.iterdir():
            path.unlink()
        assert status()["state"] == "missing"
        dest = root / "restore"
        module["restore"](latest, dest)
        assert (dest / "projects.json").read_text() == raw
        assert json.loads((dest / "enabledPorts.json").read_text()) == [4301]
        assert json.loads((dest / "serve.json").read_text()) == bundle["serve"]
        try:
            module["restore"](latest, dest)
        except FileExistsError:
            pass
        else:
            raise AssertionError("Existing destination accepted")
        try:
            module["decode"](latest.read_bytes()[:-1])
        except subprocess.CalledProcessError:
            pass
        else:
            raise AssertionError("Truncated ciphertext accepted")
print("Backup checks passed")
