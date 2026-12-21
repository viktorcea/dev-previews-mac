# Source build review

## Checked during private review

- [x] Build both apps on two Apple silicon Macs, including a clean checkout. Run `./scripts/check.sh` and verify local signatures. Inspect sample layouts at 1× and 2× offscreen.
- [x] Start, restart and stop a disposable loopback project. Check the HTTP response, job ownership, removal of the login definition and refusal to take over an occupied port.
- [x] Control the test server from a second Mac over SSH. Check that failed SSH refreshes preserve the previous rows and clear the running indicator.
- [x] Check local-only links, private routes, provider icons, mobile opt-in, hidden projects, port conflicts and Funnel exclusion with fixtures. Serve an empty index and bookmark icons over loopback HTTP.
- [x] Check GitHub discovery, clone a disposable local Git origin and reject a duplicate checkout. Check SMB host and share matching with synthetic URLs.
- [x] Encrypt a sample registry, enabled ports and synthetic Serve settings with a disposable key. Sync via iCloud, decrypt on the second Mac, compare restored files, confirm the receipt on the first Mac and remove test data.
- [x] Inspect tracked files, commit identities, artwork metadata and history. Scan the export and Git history for secrets. Repeat on the final release candidate.

- [x] The project owner tested the playground on a MacBook Pro alongside an existing installation.

## Test coverage

The review used existing macOS accounts. Offscreen layouts and loopback HTTP checks do not cover every display or phone. A fresh-account install, physical phone access, login after a reboot, the hosted clone dialog and live SMB mounting remain unverified in this edition.

See [credits and release status](credits.md) for attribution and terms and [Security](../SECURITY.md) for the trust model and private reporting.
