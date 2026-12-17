"""Run from the project root with python3 Tests/providers.py on macOS."""
import contextlib
import io
import json
from pathlib import Path
import runpy
import subprocess
import tempfile
from unittest.mock import patch

cases = [
    ("legacy.vercel.app", None, "vercel"),
    ("custom.example", "vercel", "vercel"),
    ("demo.netlify.app", None, "netlify"),
    ("new.example", " Netlify ", "netlify"),
    ("unknown.example", None, "other"),
    ("demo.netlify.app.example", None, "other"),
    ("legacy.vercel.app", "other", "other"),
    ("unknown.example", "future", "other"),
    ("unknown.example", 7, "other"),
    (None, "netlify", "private"),
    ("stopped.example", "netlify", "netlify"),
]
registry = {}
for port, (host, provider, expected) in enumerate(cases, 5000):
    project = {"mobile": True, "name": expected, "directory": "/tmp", "volume": "/"}
    if host:
        project["liveURL"] = f"https://{host}/path?a=1&b=2"
    if provider is not None:
        project["hostingProvider"] = provider
    registry[port] = project

status = runpy.run_path("host/previewctl")["status"]
output = io.StringIO()
with patch.dict(status.__globals__, listeners=lambda: {}, job=lambda port: 0 if port != max(registry) else None), contextlib.redirect_stdout(output):
    status(registry)
rows = json.loads(output.getvalue())
del rows[0]["hostingProvider"]  # Older helper
with tempfile.TemporaryDirectory() as tmp:
    binary = f"{tmp}/test"
    subprocess.run(["xcrun", "swiftc", "-swift-version", "6", "Sources/PreviewSnapshot.swift",
                    "Sources/PreviewLinkIcon.swift", "Sources/StatusClient.swift", "Sources/ProjectFolder.swift", "Tests/main.swift",
                    "-o", binary], check=True)
    mobile = json.loads(subprocess.check_output([binary], input=json.dumps(rows).encode()))

with patch.object(Path, "read_bytes", return_value=b""):
    index = runpy.run_path("host/preview-index")
assert len(mobile) == len(cases) - 1
for item, (host, _, expected) in zip(mobile, cases):
    html = index["render_row"](item)
    assert item["privateURL"] in html
    if host:
        assert f'https://{host}/path?a=1&amp;b=2' in html
        assert 'aria-label="Open live site for ' in html
        assert index[{"other": "GLOBE", "netlify": "NETLIFY", "vercel": "VERCEL"}[expected] + "_ICON"] in html
    else:
        assert 'class="live"' not in html
print("Provider checks passed")
