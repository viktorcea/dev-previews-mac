"""Check host configuration and optional features without touching installed jobs."""
import json
import os
from pathlib import Path
import runpy
import tempfile
from unittest.mock import patch

with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, HOME=tmp), patch.object(Path, "home", return_value=Path(tmp)):
    host = runpy.run_path("host/previewctl")
    support = host["SUPPORT"]
    support.mkdir(parents=True)
    registry = support / "projects.json"
    sample = json.loads(Path("projects.example.json").read_text())[0]
    registry.write_text(json.dumps([sample]))
    assert host["projects"]() == {4301: sample}
    assert host["shared_path"](sample) is None
    for bad in ([sample, sample], [dict(sample, port=4385)], [dict(sample, port=0)],
                [dict(sample, command=["npm"])], [dict(sample, directory="relative")]):
        registry.write_text(json.dumps(bad))
        try:
            host["projects"]()
        except ValueError:
            pass
        else:
            raise AssertionError("Invalid configuration accepted")

    shared = dict(sample, shareName="Studio", shareRoot=tmp, directory=str(Path(tmp) / "site"))
    assert host["shared_path"](shared) == ["Studio", "site"]
    assert host["shared_path"](dict(shared, directory="/")) is None
    catalog = runpy.run_path("host/github-catalog.py")
    assert catalog["CODE"] == Path(tmp) / "Developer"
    (support / "clone-root.txt").write_text("~/Work")
    assert runpy.run_path("host/github-catalog.py")["CODE"] == Path(tmp) / "Work"
    with patch.object(Path, "read_bytes", return_value=b""):
        index = runpy.run_path("host/preview-index")
    html = index["render_row"]({"name": "<demo>", "privateURL": "https://host.example.ts.net:4301/"})
    assert "&lt;demo&gt;" in html and "<demo>" not in html


    # Exercise the real Git clone and placement code with a local origin only.
    import subprocess
    source = Path(tmp) / "fixture"
    source.mkdir()
    env = catalog["ENV"]
    env.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
               GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0=f"url.{source.as_uri()}.insteadOf",
               GIT_CONFIG_VALUE_0="https://github.com/example/playground.git",
               GIT_ALLOW_PROTOCOL="file")
    for args in (["init", "-b", "main"],
                 ["-c", "user.name=Test", "-c", "user.email=test@example.org",
                  "commit", "--allow-empty", "-m", "Sample"]):
        subprocess.run(["git", *args], cwd=source, env=env, capture_output=True, check=True)
    repo = "example/playground"
    repos = {repo: "main"}
    registry.write_text("[]")
    assert catalog["catalog"](repos)[0]["directory"] is None
    assert not catalog["CODE"].exists()
    result = catalog["clone"](repo, "main", repos, False)
    assert Path(result["directory"]).joinpath(".git").is_dir()
    assert catalog["catalog"](repos) == [result]
    try:
        catalog["clone"](repo, "main", repos, False)
    except RuntimeError:
        pass
    else:
        raise AssertionError("Existing checkout accepted")
print("Host checks passed")
