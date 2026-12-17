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
print("Host checks passed")
