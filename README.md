# drive-folder-uploader

Upload every child folder of a local folder to Google Drive, **one folder at a time**,
verified, resumable and optionally on a schedule. macOS, no sudo.

```
~/ToUpload/                     Google Drive: My Drive/Uploads/
├── 2024-trip/      ──run 1──▶  ├── 2024-trip/
├── client-files/   ──run 2──▶  ├── client-files/
└── scans/          ──run 3──▶  └── scans/
```

Each run takes the next pending folder (alphabetical), copies it with rclone, checks every
file arrived intact (`rclone check`), records it in a ledger, then moves on. If anything fails
it stops, and the same folder is retried next run. New child folders added later are picked
up automatically.

## Setup: 4 steps, about 15 minutes, once

### 1. Install

**A. As a Claude Code plugin** (Claude runs the commands and the uploads for you):

```bash
claude plugin marketplace add sear0716/drive-folder-uploader
```

```bash
claude plugin install drive-folder-uploader@drive-folder-uploader
```

Then ask Claude: *"Set up uploading the subfolders of ~/ToUpload to my Google Drive."*
Claude still needs you for steps 2 and 4: they involve your Google account.

**B. Plain terminal, no Claude needed:**

```bash
git clone https://github.com/sear0716/drive-folder-uploader.git && cd drive-folder-uploader
```

```bash
./install.sh
```

`install.sh` installs [rclone](https://rclone.org) if missing (Homebrew if present, else the
official build into `~/.local/bin`) and puts `drive-uploader` in `~/.local/bin`.

### 2. Create your Google login ID (required)

rclone's shared, built-in Google login is used by many people at once and Google often
blocks it with **"Access blocked: Authorization Error, Error 403: rate_limit_exceeded"**.
Your own login ID ("OAuth client ID") avoids that. It is free and only you use it.

1. Open [console.cloud.google.com](https://console.cloud.google.com) with the Google account
   whose Drive you will upload to. Create a project, e.g. `rclone-drive`.
2. Search for **Google Drive API** in the top bar and click **Enable**.
3. Open **Google Auth Platform** (or search "OAuth consent screen") and click **Get started**:
   app name `rclone`, your email as support email, Audience **External**, your email as
   contact. Click **Create**.
4. In **Audience**, click **Publish app** and confirm.
   *Skip this and Google signs you out every 7 days.*
5. In **Clients**, click **Create client** → Application type **Desktop app** → **Create**.
   Keep the **Client ID** and **Client secret** open for the next step.

Don't share the Client secret or put it in files you send to others.

### 3. Configure

```bash
drive-uploader setup
```

It asks: the local folder, the Drive folder to upload into, folders per run, and whether to
keep or move uploaded folders locally. Then it continues with step 4.

### 4. Connect Google Drive

Setup asks for your Client ID and Client secret (the secret is not shown as you type), then
opens your browser. Sign in, and when Google warns **"Google hasn't verified this app"**, click
**Advanced → Go to rclone (unsafe)**. That's expected: it is your own app. Click **Allow**;
the page says **Success!**

To connect (or reconnect) later on its own, run this in Terminal:

```bash
drive-uploader connect
```

Check everything with `drive-uploader doctor`.

## Use

| Command | What it does |
|---|---|
| `drive-uploader run --dry-run` | Preview the next run; uploads nothing |
| `drive-uploader run` | Upload the next folder (or `BATCH` folders) |
| `drive-uploader status` | Uploaded / pending counts and names |
| `drive-uploader uploaded` | Ledger: folder, time, Drive path |
| `drive-uploader schedule 60` | Run every 60 min in the background (launchd), and once now |
| `drive-uploader unschedule` | Stop the schedule |
| `drive-uploader reset "name"` | Upload that folder again next run (`--all` for everything) |
| `drive-uploader connect` | Sign in again (expired or unfinished sign-in) |
| `drive-uploader logs` / `doctor` | Troubleshoot |

You get a macOS notification for each uploaded or failed folder.

## Configuration

`~/.config/drive-uploader/config` (written by `setup`, safe to edit):

| Key | Default | Meaning |
|---|---|---|
| `SOURCE_DIR` | | Local folder whose child folders are uploaded |
| `DEST_PATH` | `Uploads` | Drive folder to upload into (created if missing) |
| `REMOTE` | `gdrive` | rclone remote name (any rclone backend works, e.g. a Shared Drive remote) |
| `BATCH` | `1` | Folders per run. `0` = all pending, still one after another |
| `AFTER_UPLOAD` | `keep` | `keep`, or `move` uploaded folders to `DONE_DIR` |
| `DONE_DIR` | | Destination for `move` |
| `INTERVAL_MINUTES` | `60` | Default for `schedule` |
| `NOTIFY` | `yes` | macOS notifications |
| `RCLONE_FLAGS` | transfers 4, retries 5 | Extra rclone flags, e.g. `--bwlimit 5M` |

State and logs: `~/.local/state/drive-uploader/` (`uploaded.tsv`, `upload.log`).
Your Google sign-in is stored by rclone in `~/.config/rclone/rclone.conf`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Browser: **Error 403: rate_limit_exceeded** | You used rclone's shared login. Do step 2, then `drive-uploader connect` |
| Browser: **Google hasn't verified this app** | Expected with your own ID: Advanced → Go to rclone (unsafe) |
| `cannot reach 'gdrive:'`, or signed out after 7 days | `drive-uploader connect`. For the 7-day case, also do step 2.4 (Publish app) |
| `Operation not permitted` on a folder in Documents, Desktop, Downloads or an external drive | macOS privacy. In System Settings → Privacy & Security → Full Disk Access, add the app that runs the command: Terminal; for Claude, the helper `~/Library/Application Support/Claude/claude-code-fixed/a/claude.app` (press ⌘⇧G in the file picker); for scheduled runs, `/bin/bash`. Restart that app. Or keep the folder outside those places |
| `userRateLimitExceeded` after lots of data | Google allows about 750 GB of uploads per user per day; the next run continues |
| A folder needs uploading again | `drive-uploader reset "name"` then `drive-uploader run` |

## Good to know

- **Why rclone and not a Claude connector?** Uploading through an MCP connector pushes every
  file through the model: slow, size-limited, costly and not resumable. rclone talks to the
  Drive API directly with chunked, resumable uploads and checksum verification. The Claude
  plugin is the friendly front end.
- **Sleep:** launchd doesn't run while the Mac sleeps; it catches up when it wakes.

## Uninstall

```bash
./install.sh --uninstall
```

Keeps your config, ledger and the files on Drive. Delete `~/.config/drive-uploader` and
`~/.local/state/drive-uploader` to remove everything. To revoke Drive access, remove the
`rclone` app at [myaccount.google.com/permissions](https://myaccount.google.com/permissions).
