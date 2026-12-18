<img src="PSSO%20Reminder%20Dialog%20Icon.png" alt="PSSO Reminder Dialog" width="128">

# Jamf PSSO Reminder Dialog
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![ui][ui-swiftDialog-shield]

**macOS** script for use in **Jamf** that reminds users to finish Platform SSO registration with a swiftDialog prompt.

---

## Overview

| Script | Checks PSSO Registration | Shows Reminder Dialog | Restarts AppSSOAgent | Auto-Closes on Registration | Times Out |
|--------|--------------------------|-----------------------|----------------------|-----------------------------|-----------|
| [Jamf PSSO Reminder Dialog](Jamf%20PSSO%20Reminder%20Dialog.zsh) | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Checks if the logged-in user has completed Platform SSO registration
- Shows a swiftDialog reminder in the upper-left corner if they haven't
- Restarts AppSSOAgent to bring the Registration notification back
- Closes the dialog once registration completes or after 5 minutes

---

## Where It Looks

**Platform SSO status:**
```
/usr/bin/app-sso platform -s
```

**System-level paths:**
- `/usr/local/bin/dialog`
- `/var/tmp/psso.log` (swiftDialog command file, removed when finished)

**Log file:**
```
~/Library/Logs/ORG/Jamf PSSO Reminder Dialog <date>.log
```

---

## How It Works

1. **Check for a user**
   - Exits quietly if no one is logged in

2. **Check registration**
   - Reads `registrationCompleted` from `app-sso platform -s`
   - Exits if already registered, or fails if swiftDialog is missing

3. **Prompt the user**
   - Shows the reminder dialog (no buttons, top-left, on top)
   - Kills and relaunches AppSSOAgent so the Registration notification reappears

4. **Wait for registration**
   - Checks every 10 seconds, up to 30 times (5 minutes)
   - Logs whether registration completed or timed out

5. **Clean up**
   - Sends `quit:` to the dialog, kills any leftover Dialog process, and removes the command file

---

## Usage

Intended to be deployed as a Jamf policy:

- Must be run as root
- Scoped to computers that still need Platform SSO registration
- Requires a logged-in user, swiftDialog, and a Platform SSO configuration profile

---

## Notes for Developers

- `app-sso platform -s` isn't pure JSON, so `getRegistration` uses `grep`/`awk` instead of `jq`
- Max wait is `max_retries` × `retry_interval` — change those to adjust the timeout
- The dialog has no buttons; it closes through the command file, or `Cmd+X` via `--quitkey X`
- A timeout still exits 0 so the policy doesn't show as failed

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[ui-swiftDialog-shield]: https://img.shields.io/badge/ui-swiftDialog-yellow
