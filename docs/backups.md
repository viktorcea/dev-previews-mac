# When does the shield turn green?

[Dev Previews](../README.md) / Optional backups

The host saves an encrypted snapshot when its registry changes. A second Mac downloads the file, decrypts and checks its contents, then keeps an independent encrypted copy. When the host sees the matching verification receipt, the menu shows **Backup verified**.

This protects the project list, enabled ports and Tailscale Serve configuration. Back up your code, local changes, assets and credentials separately. A receipt records a past check. It is not a cryptographic signature or a guarantee that a future restore will succeed.

## Before you start

Use two trusted Macs with the same private iCloud Drive account, one host and one recovery Mac. Use one pair per account. The scripts assume Homebrew Python 3 and [age](https://github.com/FiloSottile/age) 1.4 or newer in `/opt/homebrew/bin`. Install the [host helper](setup.md#manage-a-server) and register at least one project. Run commands from this repository on the indicated Mac.

### 1. Generate a key on the recovery Mac

```sh
umask 077
base="$HOME/Library/Application Support/Dev Previews Mac/Backup"
mkdir -p "$base"
age-keygen -o "$base/recovery.key"
age-keygen -y "$base/recovery.key" > "$base/recipient.txt"
```

Keep the full private key in a secure independent vault as well. Never put it in the synced backup folder. If you already have a recovery key, keep it and skip generation. Changing keys will not unlock older files.

### 2. Set up the host

```sh
umask 077
base="$HOME/Library/Application Support/Dev Previews Mac/Backup"
mkdir -p "$base"
mkdir -p "$HOME/Library/Mobile Documents/com~apple~CloudDocs/Dev Previews Mac Backups"
```

Transfer **only recipient.txt** from the recovery Mac to that host’s Backup directory over a trusted connection. Verify it matches. Run `./scripts/install-backup.sh backup`. Check iCloud Drive for the first encrypted file.

### 3. Verify on the recovery Mac

Once the folder syncs, run `./scripts/install-backup.sh archive`. Look in `$base/History` for the encrypted copy. The synced folder also gets an empty `.verified` receipt named for the snapshot. Only filenames and receipts are visible without decryption.

Both jobs run at login, on relevant file events and hourly while signed in. The host skips unchanged settings. Each location retains up to 90 snapshots. Deleting a synced copy does not delete its local History copy.

### 4. Test a restore

On the recovery Mac, choose an encrypted file from History. The script refuses to overwrite an existing folder.

```sh
base="$HOME/Library/Application Support/Dev Previews Mac/Backup"
snapshot=$(find "$base/History" -type f -name 'registry-*.age' | sort | tail -1)
destination=$(mktemp -d)/restore
"$base/registry-backup.py" restore "$snapshot" "$destination"
```

Compare the restored settings privately. Review every command, path, port and environment value before restoring the registry. Use enabledPorts.json and serve.json as references for rebuilding jobs and routes. Remove temporary plaintext after the check.

**Verification pending** usually means the second Mac is offline, iCloud is catching up, or the archive job failed. Check both Macs’ registry logs in `~/Library/Logs/DevPreviewsMac`. An overdue warning means more than two hours have passed since a successful host check. The snapshot can be much older if nothing changed.
