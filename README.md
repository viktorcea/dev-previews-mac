![Dev Previews for Mac. Four sample projects show a running preview, live hosting shortcuts, a stopped server and a verified backup.](docs/cover.webp)

<p align="center">
  <a href="#try-the-demo"><strong>Try the demo</strong></a> &nbsp; · &nbsp;
  <a href="docs/setup.md">Connect a project</a> &nbsp; · &nbsp;
  <a href="docs/backups.md">Set up backups</a> &nbsp; · &nbsp;
  <a href="SECURITY.md">Privacy</a>
</p>

# Dev Previews

You’ve changed a headline on your Mac. Now you want to see where it wraps on your phone. Which tab has the latest version? Is the server still running? What’s on the live site?

**Dev Previews puts those answers in one row.** Open the working preview, compare it with the published site, or jump back to the project folder. Your development server can run on the Mac in front of you or on another Mac you reach over SSH.

## Try the demo

On a Mac with **macOS 14 or later** and **Swift 6** from Xcode or its Command Line Tools, run these commands from the downloaded source folder.

```sh
./scripts/build-app.sh
open -n "build/Dev Previews Mac.app" --args --demo
```

The demo opens a read-only window with sample projects. It skips network checks, account access and installation. Close the window when you’re done.

**Ready for your own projects?** [Open your first preview →](docs/setup.md#open-your-first-preview)

## Read a row

| In the menu | What it tells you |
| :--- | :--- |
| **Running** | A server is listening on that port. Open the page to check the actual result. |
| **Server icon** | Open the private preview through Tailscale Serve, or a managed local server on this Mac. |
| **Vercel · Netlify · Globe** | Open the live site, even if development has stopped. A globe covers other or unknown hosts. |
| **Copy** | Save the private link when there’s no live site. With both links, you can copy either from **…**. |
| **Last known** | The Mac didn’t answer. The menu keeps the last results visible and marks them as stale. |

## One bookmark for your phone

Choose which projects to include in a private, read-only list. Bookmark the list once on your phone or tablet. Tap a project name for the running preview or its hosting icon for the live site. Start, stop and restart stay on the Mac.

[Set up the mobile list →](docs/setup.md#mobile-list)

## Make it your own

- **Work across two Macs.** Check a remote host over SSH. Give a project a shared folder mapping to reveal it in Finder. [Remote setup](docs/setup.md#another-mac)
- **Pick up a branch.** Enable GitHub in the menu to discover repositories tagged `dev-previews`. Choose a branch and confirm the destination before cloning. [GitHub setup](docs/setup.md#github)
- **Recover the setup.** Save encrypted snapshots of your project list, login choices and Serve routes. A second Mac checks the snapshot before the shield turns green. [How verification works](docs/backups.md)

<details>
<summary><strong>Build, test and review</strong></summary>

This is an early source build for macOS. The build scripts sign locally for your Mac. There’s no notarized download yet. The host scripts currently target Apple silicon with Homebrew under `/opt/homebrew`.

Run `./scripts/check.sh` with Python 3 and age 1.4+ available. It builds both apps, checks their signatures, exercises provider icons and mobile visibility, and restores synthetic backups using temporary keys. It does not install login jobs.

[Source review checklist](docs/review.md) · [Security and privacy](SECURITY.md)

</details>

## Why I built it

One evening a saved link to my portfolio stopped working. Another prototype on the same machine loaded just fine. The link was right. The server had stopped.

I wanted a menu that could tell me the difference.

Inspired by [Eduard Wieandt’s Port Menu](https://github.com/wieandteduard/port-menu). Built with SwiftUI and help from Codex. [Credits and release status](docs/credits.md)
