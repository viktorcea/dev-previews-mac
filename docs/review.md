# Before publication

Keep this repository private until the owner approves a specific release commit. Use reviewed source exports with a fresh history. Never mirror a working installation.

## Review on a clean Mac

- [ ] Follow the README from a fresh account. Inspect the demo at standard and Retina scale.
- [ ] Open one test project locally and from a second Mac. Check SSH failure and **Last known**.
- [ ] Exercise Start, Stop, Restart, a conflicting listener, login after restart and removal.
- [ ] Check the optional mobile index from a phone. Confirm an unlisted project stays absent.
- [ ] Test GitHub discovery, cancel and clone with a disposable repo. Test Finder with and without an SMB share.
- [ ] Exercise the optional two-Mac iCloud workflow with a fresh key. Test a restore before relying on the shield.

## Review the release

- [ ] Build from a clean clone and run `./scripts/check.sh`.
- [ ] Inspect the files, full history, commit identities, images and metadata. Scan for secrets and machine-specific details. Exclude builds and local configuration.
- [ ] Review SSH, launch jobs, registry validation, mobile access and the verification receipt model.
- [ ] Confirm attribution, brand usage, distribution terms and the project license. Set up a private security reporting channel and update the review label.
- [ ] Approve the final commit and visibility change separately. Publish a link only after the public URL works.
