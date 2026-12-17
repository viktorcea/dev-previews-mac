# Before publication

Keep the repository private until the owner approves a specific release commit. Export reviewed source with a fresh history. Never mirror a working installation.

## Checked during private review

- [x] Build both apps on two Apple silicon Macs, including a clean checkout. Run `./scripts/check.sh` and verify local signatures. Inspect sample layouts at 1× and 2× offscreen.
- [x] Start, restart and stop a disposable loopback project. Check the HTTP response, job ownership, removal of the login definition and refusal to take over an occupied port.
- [x] Control the test server from a second Mac over SSH. Check that failed SSH refreshes preserve the previous rows and clear the running indicator.
- [x] Check local-only links, private routes, provider icons, mobile opt-in, hidden projects, port conflicts and Funnel exclusion with fixtures. Serve an empty index and bookmark icons over loopback HTTP.
- [x] Check GitHub discovery, clone a disposable local Git origin and reject a duplicate checkout. Check SMB host and share matching with synthetic URLs.
- [x] Encrypt a sample registry, enabled ports and synthetic Serve settings with a disposable key. Sync via iCloud, decrypt on the second Mac, compare restored files, confirm the receipt on the first Mac and remove test data.
- [x] Inspect tracked files, commit identities, artwork metadata and history. Scan the export and Git history for secrets. Repeat on the final release candidate.

## Hands-on checks still needed

- [ ] Follow the README in a fresh macOS account. Check the demo on standard and Retina displays.
- [ ] Open a private HTTPS preview from a second device and the mobile index on a phone on a test network. Check an unlisted project is absent.
- [ ] In a disposable session, confirm login after restart, then stop and uninstall. Check the next login is clean.
- [ ] Cancel the GitHub clone dialog, then confirm a disposable hosted checkout. Check Finder locally and with a mounted and unmounted test share.

## Release decisions

- [ ] Repeat the security review after final edits. Check SSH options, job ownership, trusted registry commands, mobile access and the limits of the synced receipt described in [Security](../SECURITY.md).
- [ ] Confirm [credits](credits.md), provider marks and license terms. Review the [Vercel guidelines](https://vercel.com/geist/brands) and the [Netlify brand update](https://www.netlify.com/blog/where-apps-come-to-life/). Resolve the simplified Netlify symbol before distribution.
- [ ] Choose a private reporting contact, update the review label and approve the final commit and visibility change separately.
- [ ] After publication, enable [GitHub private vulnerability reporting](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/configure-vulnerability-reporting/configure-for-a-repository), verify the reporting link and check anonymous access before linking the project elsewhere.
