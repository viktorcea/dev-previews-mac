"""List tagged GitHub repos and clone a selected branch on the preview host."""
import argparse
import ctypes
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit
from uuid import uuid4

HOME = Path.home()
REGISTRY = HOME / "Library/Application Support/Dev Previews Mac/projects.json"
ROOT_FILE = REGISTRY.with_name("clone-root.txt")
CODE = Path(ROOT_FILE.read_text().strip()).expanduser() if ROOT_FILE.exists() else HOME / "Developer"
if not CODE.is_absolute():
    sys.exit("Set an absolute checkout directory in clone-root.txt.")
TOPIC = "dev-previews"
RENAME_EXCL = 0x00000004  # Darwin renamex_np
ENV = dict(os.environ, GH_HOST="github.com", GH_PROMPT_DISABLED="1", GIT_TERMINAL_PROMPT="0",
           GIT_ASKPASS="/usr/bin/false")


def run(*args, timeout=15, check=True):
    return subprocess.run(args, capture_output=True, text=True, env=ENV, timeout=timeout, check=check)


def repository_id(value):
    if value.lower().startswith("git@github.com:"):
        value = "ssh://git@github.com/" + value.split(":", 1)[1]
    try:
        url = urlsplit(value)
        if url.hostname != "github.com" or url.scheme not in {"http", "https", "ssh"}:
            return None
    except ValueError:
        return None
    return url.path.strip("/").lower().removesuffix(".git")


def tagged_repositories():
    try:
        response = run("gh", "repo", "list", "--topic", TOPIC, "--no-archived", "--limit", "1000",
                       "--json", "nameWithOwner,defaultBranchRef")
    except FileNotFoundError as error:
        raise RuntimeError("Install GitHub CLI on this Mac to list its GitHub projects.") from error
    except subprocess.CalledProcessError as error:
        if run("gh", "auth", "status", "--hostname", "github.com", check=False).returncode:
            raise RuntimeError("Sign in to GitHub CLI on this Mac, then refresh.") from error
        raise RuntimeError("Could not load GitHub projects. Check the connection and refresh.") from error
    return {
        row["nameWithOwner"]: row["defaultBranchRef"]["name"]
        for row in json.loads(response.stdout)
        if row["defaultBranchRef"] and re.fullmatch(r"[\w-]+/[\w.-]+", row["nameWithOwner"], re.ASCII)
        and row["nameWithOwner"].rsplit("/", 1)[1] not in {".", ".."}
    }


def checkouts():
    try:
        projects = json.loads(REGISTRY.read_text())
    except FileNotFoundError:
        projects = []
    directories = [Path(project["directory"]) for project in projects]
    directories.extend(sorted(CODE.glob("*")))
    found = {}
    for directory in dict.fromkeys(directories):
        if directory.name.startswith(".") or not (directory / ".git").exists():
            continue
        remotes = run("git", "-C", str(directory), "config", "--get-all", "remote.origin.url",
                      check=False).stdout.splitlines()
        for remote in remotes:
            slug = repository_id(remote)
            if slug:
                found.setdefault(slug, directory)
    return found


def serialize(repo, branch, directory):
    return {
        "nameWithOwner": repo,
        "defaultBranch": branch,
        "directory": str(directory) if directory else None,
        "destination": str(CODE / repo.split("/", 1)[1]),
    }


def catalog(repos):
    found = checkouts()
    return [serialize(repo, repos[repo], found.get(repo.lower()))
            for repo in sorted(repos, key=str.lower)]


def clone_checkout(repo, branch, checkout):
    try:
        run("git", "-c", "credential.interactive=never", "clone", "--branch", branch,
            "--no-recurse-submodules", "--", f"https://github.com/{repo}.git", str(checkout), timeout=240)
    except subprocess.CalledProcessError as error:
        raise RuntimeError("Git could not clone that branch. Check the branch name and GitHub access on this Mac.") from error
    actual_branch = run("git", "-C", str(checkout), "branch", "--show-current").stdout.strip()
    if branch != actual_branch:
        raise RuntimeError("GitHub did not return a branch with that name.")


def clone(repo, branch, repos, login_session):
    if repo not in repos:
        raise RuntimeError("This repository is no longer tagged for Dev Previews.")
    if repo.lower() in checkouts():
        raise RuntimeError("This repository already has a checkout on the selected Mac. Refresh the list.")
    ref = run("git", "check-ref-format", "--branch", branch, check=False)
    if ref.returncode or ref.stdout.strip() != branch:
        raise RuntimeError("Enter a valid Git branch name.")
    if any(path.is_symlink() and not path.is_dir() for path in (CODE.parent, CODE)):
        raise RuntimeError("The checkout folder is unavailable. Check that its drive is mounted.")

    CODE.mkdir(parents=True, exist_ok=True)
    destination = CODE / repo.split("/", 1)[1]
    if os.path.lexists(destination):
        raise FileExistsError(f"A folder already exists at {destination}.")

    with tempfile.TemporaryDirectory(prefix=".dev-previews-clone-", dir=CODE) as staging:
        checkout = Path(staging) / "checkout"
        if login_session:
            # Read the keychain in the GUI session, then move into the host's code folder over SSH.
            with tempfile.TemporaryDirectory(prefix="dev-previews-checkout-") as scratch:
                downloaded = Path(scratch) / "checkout"
                run_in_login_session(["stage-clone", "--", repo, branch, str(downloaded)], timeout=252)
                shutil.move(downloaded, checkout)
        else:
            clone_checkout(repo, branch, checkout)
        rename = ctypes.CDLL(None, use_errno=True).renamex_np
        rename.argtypes = (ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint)
        rename.restype = ctypes.c_int
        if rename(os.fsencode(checkout), os.fsencode(destination), RENAME_EXCL) != 0:
            error = ctypes.get_errno()
            raise OSError(error, os.strerror(error), destination)
    return serialize(repo, repos[repo], destination)


def run_in_login_session(arguments, timeout):
    # A headless SSH login cannot read the signed-in user's macOS keychain.
    domain = f"gui/{os.getuid()}"
    label = f"local.devpreviews.mac.github.{uuid4().hex}"
    with tempfile.TemporaryDirectory(prefix="dev-previews-github-") as directory:
        stage = Path(directory)
        definition = stage / "job.plist"
        output = stage / "stdout"
        diagnostic = stage / "stderr"
        definition.write_bytes(plistlib.dumps({
            "Label": label,
            "RunAtLoad": True,
            "ProgramArguments": [sys.executable, str(Path(__file__).resolve()), *arguments],
            "EnvironmentVariables": {"PATH": ENV["PATH"]},
            "StandardOutPath": str(output),
            "StandardErrorPath": str(diagnostic),
        }))
        if run("/bin/launchctl", "bootstrap", domain, str(definition), check=False).returncode:
            raise RuntimeError("Sign in to macOS on the SSH host to use its GitHub login.")
        try:
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                if output.exists():
                    content = output.read_text()
                    if content.endswith("\n"):
                        return json.loads(content)
                if diagnostic.exists():
                    message = diagnostic.read_text()
                    if message.endswith("\n"):
                        raise RuntimeError(message.strip())
                time.sleep(0.2)
            raise RuntimeError("The selected Mac did not finish its GitHub request. Try again.")
        finally:
            run("/bin/launchctl", "bootout", f"{domain}/{label}", check=False)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--login-session", action="store_true")
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list")
    commands.add_parser("tagged")
    clone_command = commands.add_parser("clone")
    clone_command.add_argument("repo")
    clone_command.add_argument("branch")
    staging_command = commands.add_parser("stage-clone")
    staging_command.add_argument("repo")
    staging_command.add_argument("branch")
    staging_command.add_argument("path", type=Path)
    args = parser.parse_args()
    if args.action == "tagged":
        result = tagged_repositories()
    elif args.action == "stage-clone":
        clone_checkout(args.repo, args.branch, args.path)
        result = True
    else:
        repos = run_in_login_session(["tagged"], timeout=26) if args.login_session else tagged_repositories()
        result = catalog(repos) if args.action == "list" else clone(args.repo, args.branch, repos, args.login_session)
    print(json.dumps(result))


if __name__ == "__main__":
    try:
        main()
    except subprocess.TimeoutExpired:
        sys.exit("The GitHub operation took too long. Try again.")
    except (OSError, RuntimeError, ValueError) as error:
        sys.exit(str(error))
