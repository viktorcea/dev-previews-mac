# Connect a project

[Dev Previews](../README.md) / Setup

Start on the Mac that runs the development server. Commands below assume you’re in the source folder. Use a trusted project, a signed-in desktop session and an unused port. Replace all sample values with your own.

## Open your first preview

1. [Build the app](../README.md#try-the-demo). Install and sign in to Tailscale. Check that `tailscale serve status` works in Terminal. The app searches `/usr/local/bin` and `/opt/homebrew/bin` for the CLI.
2. Start a local development server. For a Vite project, run `npm run dev -- --host 127.0.0.1 --port 4301 --strictPort` in the project folder. Check the page at `http://127.0.0.1:4301` first.
3. If you already use [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve), reuse the private HTTPS route. Otherwise, check your access rules, confirm port 4301 is free in Serve, and decide whether to enable [HTTPS certificates](https://tailscale.com/docs/how-to/set-up-https-certificates). The certificate’s DNS name is recorded in public transparency logs. Use a machine name you’re comfortable disclosing.

```sh
tailscale serve status
tailscale serve --bg --https=4301 http://127.0.0.1:4301
open "build/Dev Previews Mac.app"
```

4. Click the arrow in the menu bar. Find port 4301, then click the server icon. Try the same private URL on a second device on your tailnet. For a Vite host warning, allow just your exact Serve hostname in the Vite configuration or via `__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS` when starting Vite.
5. Change a headline and refresh both pages. You can stop here if you only need links.

The menu matches HTTPS routes to loopback ports. A running process alone does not guarantee the site loads. The menu ignores routes marked for public Funnel access. Check your own tailnet rules before sharing any service.

## Manage a server

This optional step adds Start, Stop, Restart and login jobs. The helper expects a project directory with `package.json` and Homebrew Python 3 at `/opt/homebrew/bin/python3`. Stop the manually started server before letting Dev Previews manage the same port.

```sh
./scripts/build-host.sh
./scripts/install-host.sh
support="$HOME/Library/Application Support/Dev Previews Mac"
open -e "$support/projects.json"
```

Copy the structure from [projects.example.json](../projects.example.json) into the empty array’s file. Keep it a single JSON array. Preserve any existing projects. Treat this file like executable code. Only use commands and projects you trust.

| Field | Value |
| --- | --- |
| `port`, `name` | Unique local port and display name. Reserve 4385 for the mobile list. |
| `directory`, `volume` | Absolute project directory and its mount point. Use `/` for the startup disk. |
| `command` | Array starting with an absolute executable path. Check `command -v npm`. Bind to loopback, use the registered port and fail if busy. |
| `environment` | Optional string values. Avoid credentials. |
| `liveURL` | Optional HTTPS address with no embedded credentials. |
| `hostingProvider` | Set `vercel`, `netlify` or `other` for custom domains. Without it, the app recognizes subdomains of vercel.app and netlify.app. |
| `mobile` | Set the Boolean `true` to include this running project on the mobile list. Defaults to off. |

Validate the file with `"$support/previewctl" status`. Refresh the menu. Choose **… → Start** on the project. Start enables a per-user login job. Stop removes the job. Restart keeps it enabled. A process outside the manager keeps its port. A missing project or volume makes the helper wait.

To install the menu in your Applications folder and start it at login, run `./scripts/install-menu.sh 'build/Dev Previews Mac.app'`. Quit the copy in the build folder first. The installer replaces a previous installed copy of Dev Previews Mac.

## Another Mac

Build the menu on the second Mac. Use an account already authorized for SSH on the host. Verify the host key independently, then check that `ssh -T -o BatchMode=yes user@host tailscale serve status --json` works without prompts. Use the full CLI path if necessary.

Choose **… → Connect to SSH Host…** in the header. Enter `user@host`. Choose **Use This Mac** to switch back. Install the management helper on the host if you want remote server controls.

Remote Finder access is optional. If you already share a folder over SMB, add `"shareRoot": "/Users/example/Developer"` and `"shareName": "Studio"` to the project on the host, using the actual shared directory and share name. The project must be inside it. Verify the hostname in the connection prompt before signing in. Local Finder access uses the project directory directly.

## Mobile list

Install the menu and helper on the same Mac. Opt projects in with `"mobile": true`. Check port 4385 is free locally and that Serve HTTPS port 443 is unused. Skip this step if another service already uses that route.

```sh
./scripts/install-index.sh
curl -fsS http://127.0.0.1:4385/
```

Review the list before sharing. Anyone allowed to reach the index can see its listed names, ports and URLs. Access to each linked site is separate. If appropriate, run `tailscale serve --bg --https=443 http://127.0.0.1:4385` and bookmark the resulting HTTPS URL. Keep Funnel off.

## GitHub

Install Git and GitHub CLI on the selected Mac. Sign in with `gh auth login` and configure Git for authenticated HTTPS clones. Tag a repository you own with `dev-previews`. Choose **… → Show GitHub projects**. This preference follows the menu when you switch hosts. **Hide GitHub projects** stops automatic catalog requests.

The catalog checks registered directories and immediate children of `~/Developer`. To change the clone location, put an absolute directory path on one line in `~/Library/Application Support/Dev Previews Mac/clone-root.txt`. Remote discovery uses the host’s signed-in macOS session. Cloning leaves existing folders intact and never starts a project automatically.

## Undo setup

- Stop each managed server from the menu before removing the helper. Quit the menu.
- For each optional job you installed, run `launchctl bootout "gui/$(id -u)/LABEL"` and move its matching `~/Library/LaunchAgents/LABEL.plist` out of that directory. Replace LABEL with `local.devpreviews.mac.menu.login`, `local.devpreviews.mac.index`, `local.devpreviews.mac.registry.backup` or `local.devpreviews.mac.registry.archive` as appropriate.
- Remove only Serve routes you added, for example `tailscale serve --https=4301 off`. Check `tailscale serve status` afterward.
- Move the installed app to the Trash. Preserve settings and any recovery keys in Application Support. Logs are in `~/Library/Logs/DevPreviewsMac`.

## Test alongside another menu

Run `open -n "build/Dev Previews Mac.app" --args --test-label` to display **Test** in the menu bar. This only changes the label. Copies of Dev Previews Mac share preferences, the helper and the same login jobs. Use a separate macOS account if you already run this edition. For a completely passive preview, use the [read-only demo](../README.md#try-the-demo).

With no Serve route, a running registered server owned by the local helper gets a loopback link on that Mac. Remote clients and the mobile list never receive this local link. Stop the test project before quitting. Quitting alone leaves its login job enabled.
