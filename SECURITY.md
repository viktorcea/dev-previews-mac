# Privacy and security

Dev Previews runs with the privileges of your signed-in macOS account. Only use it on Macs you control and with projects you trust.

- **Demo.** Sample data only. The demo skips the server query and GitHub integration.
- **Menu.** Reads local processes, working directories and Tailscale routes. Remote mode runs commands through your existing SSH account with strict host-key checking. Connecting grants the capabilities of that account. Use a trusted host and limit its permissions.
- **Controls.** A registered command runs as your user and can run at login. Keep the registry owner-only, outside Git. Treat untrusted backups and project scripts as executable content. Avoid secrets in URLs, logs and environment fields.
- **Mobile list.** The index listens on loopback and has no login page. You control remote access through Tailscale Serve and your tailnet rules. List only projects intended for everyone with that access. The app does not create Serve routes for you. [HTTPS certificates](https://tailscale.com/docs/how-to/set-up-https-certificates) can disclose DNS names in public certificate logs.
- **GitHub.** Optional. Uses the selected Mac’s GitHub CLI credentials and Git configuration, including access to private repositories. Check repo ownership and the destination before cloning.
- **Backups.** Optional. The host encrypts the registry and Serve configuration before writing to iCloud Drive. Keep the decryption key and any restored files private. Snapshot filenames reveal timing. The receipt is an empty file named for the snapshot. It indicates a successful check by the recovery workflow, but anyone with write access to the sync folder could create or remove one. It does not authenticate the recovery Mac or guarantee the current file is intact. Test a restore from local History.
- **Sharing a report.** Remove hostnames, usernames, paths, project names, IPs and credentials. Never post a real registry, backup, key or raw status dump. Reproduce issues with synthetic data.

During private review, report security concerns directly to the maintainer through the channel used for your invitation. Avoid public issues for sensitive reports.
