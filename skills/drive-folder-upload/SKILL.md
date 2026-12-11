---
name: drive-folder-upload
description: Set up, run, schedule, check or troubleshoot uploading the child folders of a local Mac folder to Google Drive one folder at a time. Use when the user says things like "upload my folders to Google Drive", "back up these subfolders to Drive one by one", "how far is the Drive upload", "upload the next folder", "schedule the Drive upload", or "why did the Drive upload fail".
---

# Drive folder upload

The work is done by the `drive-uploader` command (bundled in this plugin, built on rclone).
It uploads each child folder of `SOURCE_DIR` into `DEST_PATH` on Google Drive, one at a time,
verifies it with `rclone check`, records it in a ledger, and only then moves on.
A failed folder is retried on the next run. Runs never overlap (lock file).

Do NOT upload files through the Google Drive connector (MCP) for this task: it passes file
contents through the conversation, has size limits, and can't resume. Always use `drive-uploader`.

## 1. Make sure it is installed

Run `command -v drive-uploader || ls ~/.local/bin/drive-uploader`. If missing:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/install.sh"
```

It installs rclone if needed (Homebrew, or the official rclone.org build into `~/.local/bin`)
and copies `drive-uploader` to `~/.local/bin`. If `~/.local/bin` is not on PATH, call it as
`~/.local/bin/drive-uploader`. The schedule points at this installed copy, not the plugin cache.

## 2. Check folder access first

List the source folder (`ls "<folder>"`). If it says `Operation not permitted`, macOS is
blocking Claude (common for Documents, Desktop, Downloads, external drives). Restarting
Claude after granting "Files & Folders" access is often not enough: the commands run in a
helper app. Tell the user to add it under System Settings → Privacy & Security → Full Disk
Access with **+**, pressing ⌘⇧G and pasting
`~/Library/Application Support/Claude/claude-code-fixed/a/claude.app`, then restart Claude.
Or they can move the folder to their home folder. Don't continue until `ls` works.

## 3. Configure

Ask the user for anything you don't know, in one message:
- the local folder that holds the child folders (absolute path),
- the Google Drive folder to upload into (default `Uploads`),
- folders per run (`1` = one at a time; `0` = all pending, still one after another),
- keep uploaded folders in place, or move them to a "done" folder (and where),
- whether to run automatically, and how often (minutes).

Then save the settings (this does not sign in yet):

```bash
drive-uploader setup --source "/path/to/parent" --dest "Uploads" --batch 1 --after keep
```

## 4. Connect Google Drive: the user does this

First check: `rclone lsd gdrive: --max-depth 1`. If it works, skip this step.

Otherwise the user needs **their own Google login ID** (OAuth client ID). rclone's shared
login is usually blocked with "Error 403: rate_limit_exceeded", so don't start with it.
Give the user the steps from the README section "Create your Google login ID":
Cloud Console project → enable Google Drive API → Google Auth Platform: Get started
(External) → Audience: **Publish app** (else sign-out after 7 days) → Clients: Create
client, **Desktop app**.

Then have them run, **in their own Terminal**:

```bash
~/.local/bin/drive-uploader connect
```

It asks for the Client ID and the hidden Client secret, then opens the browser. They sign in,
click Advanced → Go to rclone (unsafe) at the "unverified app" warning, then Allow.
Never ask the user to paste the Client secret into the chat, and never type it yourself.
`connect` also removes an unfinished or expired sign-in before starting.

Confirm with `drive-uploader doctor` once they say it's done.

## 5. Preview, run, automate

```bash
drive-uploader run --dry-run     # shows what would be uploaded, uploads nothing
drive-uploader run               # uploads the next BATCH folder(s)
drive-uploader schedule 60       # run every 60 minutes via launchd (also runs once now)
drive-uploader unschedule
```

Large folders can take a long time: run `drive-uploader run` in the background and check
`drive-uploader status` / `drive-uploader logs` instead of waiting on it.
Scheduled runs on a protected folder (Documents etc.) need Full Disk Access for `/bin/bash`.

After a run, confirm the result: `rclone lsl "gdrive:<DEST_PATH>"` and `drive-uploader uploaded`.

## Troubleshooting

Run `drive-uploader doctor` first, then `drive-uploader logs 80`.

| Symptom | Fix |
|---|---|
| Browser: Error 403 rate_limit_exceeded | Shared login was used. User creates own login ID (step 4), runs `drive-uploader connect` |
| `cannot reach 'gdrive:'`, or signed out after 7 days | User runs `drive-uploader connect` in Terminal; for 7 days, also Publish app in Google Auth Platform → Audience |
| `Operation not permitted` | macOS privacy, see step 2. Scheduled runs: Full Disk Access for `/bin/bash` |
| `userRateLimitExceeded` after lots of data | Google allows about 750 GB uploaded per user per day; the next run continues |
| Need to re-upload a folder | `drive-uploader reset "<folder name>"` then `drive-uploader run` |

Config: `~/.config/drive-uploader/config` (shell `KEY=value`, safe to edit).
State and logs: `~/.local/state/drive-uploader/`.
