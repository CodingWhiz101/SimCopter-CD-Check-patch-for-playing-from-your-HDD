# SimCopter on Windows 95 Without a Working CD Drive

Guide for installing an owned SimCopter disc (EA Classics) entirely on the hard drive when the PC’s optical drive is broken or missing.

Official Setup only copies a thin subset of the game. Large media stays on the CD, and `SimCopter.exe` still checks for a CD-ROM at launch. This walkthrough covers a normal HDD install, merging the remaining disc files into that folder, then patching the executable so it no longer demands the disc.

**Verified against:** Classics `SimCopter.exe` (file version 1.0.1.4)  
**Unpatched MD5:** `6bc646d182ab8625a0d2394112334005`

If your MD5 differs (for example after applying official patch 1.02), the hex offsets below may not match—re-locate the byte patterns before editing.

---

## What you need

1. **Your SimCopter disc contents** available as a folder tree (ripped/copied from the CD on a machine that can read it, or from a USB stick you prepared earlier). You should see things like `setup.exe`, `SimCopter\`, `Classics\`, `Upgr1.2\`, etc.
2. A **Windows 95 PC** with enough free disk space (~500 MB+ recommended after merging radio and movies).
3. A way to move files onto that PC (USB floppy/ZIP/network/another computer’s shared folder—whatever you use).
4. Optional but easier: a **modern PC** with a hex editor or PowerShell to run `patch-cd-check.ps1`, then copy the patched exe back to Win95.

In the steps below:

- **Disc folder** = root of your dumped CD (contains `SimCopter\`, `setup.exe`, …)
- **Install folder** = where Setup put the game, usually  
  `C:\Program Files\Maxis\SimCopter\`  
  (Confirm by finding `SimCopter.exe` there.)

---

## Step 1 — Install the game on Windows 95

1. Copy the **entire disc folder** onto the Win95 hard drive temporarily (for example `C:\SIMCD\`), or run Setup from whatever media you can still mount.
2. Run Setup the normal way:
   - Classics disc: use the Classics / Install flow, **or**
   - Run `setup.exe` from the disc folder.
3. Install to the default location (or note a custom path). Prefer a full/hard-disk style install if the installer offers media choices.
4. Confirm the install folder contains at least:
   - `SimCopter.exe`
   - Folders such as `Bmp`, `Cities`, `Fonts`, `GEO`, `Sound`, `Smk`, `X`
5. Try launching once if you like. With no working CD you should see:

   > Please insert the SimCopter CD-ROM or select 'Cancel' to quit SimCopter.

   That is expected before the later patch.

You can delete the temporary full disc copy from the HDD later to reclaim space; keep it until Step 2 is done.

---

## Step 2 — Merge remaining disc files into the install folder

Setup leaves radio, many cinematics, help, and tweaker files on the CD. Copy them from the disc’s game payload into the install folder.

**Source root:** `DiscFolder\SimCopter\`  
**Destination root:** `InstallFolder\` (same directory as `SimCopter.exe`)

Merge into the **existing** folders beside the exe. Do **not** create `InstallFolder\SimCopter\SimCopter\`.

| Copy from disc | Into install folder |
|----------------|---------------------|
| `SimCopter\Sound\radio\` (entire folder) | `Sound\radio\` |
| Extra WAVs sitting directly in `SimCopter\Sound\` (e.g. `career.wav`, `hangar.wav`, `valk.wav`) | `Sound\` |
| Extra files in `SimCopter\smk\` (especially `*_b.smk`, intros, credits) | `Smk\` |
| `SimCopter\help\` (entire folder) | `help\` |
| `SimCopter\tweak\` (entire folder) | `tweak\` |

Allow overwrites when names collide. Plan on roughly **430+ MB** free for radio + hi-res movies.

### Checklist

**Required for radio and full movies**

- [ ] `Sound\radio\` → install `Sound\radio\` (~154 files, ~180 MB)
- [ ] Missing root WAVs under `Sound\`
- [ ] Missing `Smk\` files, especially `*_b.smk` (~35 files, ~250 MB)

**Recommended**

- [ ] `help\` (F1 / docs)
- [ ] `tweak\` (Tweaker + `.twk` files)

**Usually already present from Setup — skip**

- `Bmp\`, `Cities\`, `Fonts\`, `GEO\`, `X\`
- `Sound\english\`, `Sound\people\`
- `My Saved Cities\` (keep your saves)

**Optional**

- [ ] `copter.cfg` only if missing—don’t overwrite a config after you’ve played
- [ ] Official `Upgr1.2` later if you want 1.02; if that replaces the exe, **re-check MD5 and re-apply the CD patch**

After this step the install folder should be a self-contained game tree on the HDD. Launching will still hit the CD dialog until Step 3.

---

## Step 3 — Patch `SimCopter.exe`

The dialog is a CD-ROM drive check. Two small byte edits remove that gate. The game can already fall back to the install folder for media; the patch stops it from failing the launch anyway.

Work on a **copy** of the exe if you prefer (USB the install’s `SimCopter.exe` to another PC, patch, copy back).

### Option A — Script (modern Windows)

```powershell
.\patch-cd-check.ps1 -ExePath "D:\path\to\SimCopter.exe"
```

The script verifies the known Classics MD5 (unless `-Force`), writes `SimCopter.exe.bak` on first run, applies both patches, and prints the new hash.

### Option B — Hex edit by hand

Open `SimCopter.exe` in a hex editor. Apply **both** changes.

#### Patch 1 — Skip the insert-CD dialog

| | |
|--|--|
| **File offset** | `0x34DAF` |
| **VA** (ImageBase `0x400000`) | `0x004359AF` |
| **Find** | `85 C0 0F 85 C4 00 00 00` |
| **Replace** | `E9 C7 00 00 00 90 90 90` |

Replaces `test eax,eax` / conditional jump with an unconditional jump to the success path.

#### Patch 2 — Default CD-check success flag to success

| | |
|--|--|
| **File offset** | `0x35328` |
| **VA** | `0x00435F28` |
| **Find** | `C7 44 24 10 00 00 00 00` |
| **Replace** | `C7 44 24 10 01 00 00 00` |

Changes `mov dword ptr [esp+0x10], 0` to `…, 1`.

#### Expected MD5

| State | MD5 |
|-------|-----|
| Unpatched Classics | `6bc646d182ab8625a0d2394112334005` |
| After both patches | `3faf31c70485b7f380ace63af1a8226d` |

Rollback: restore `SimCopter.exe.bak` over `SimCopter.exe`.

### What the check does (short)

```
call CD_Check          ; scans drives for GetDriveType == CD-ROM (5)
test eax, eax
jne  continue_game
; else MessageBox: "Please insert the SimCopter CD-ROM..."

; If no CD is found, CD_Check can still point media at the install
; folder, but it returns 0 — which is why the dialog appears.
```

---

## Step 4 — Play

1. Ensure the patched `SimCopter.exe` is in the install folder on the Win95 machine.
2. Launch from the Start Menu shortcut or the exe directly.
3. Confirm: no insert-CD dialog, radio works, city/intro movies look correct.

---

## Troubleshooting

| Symptom | Likely fix |
|---------|------------|
| Still asks for CD | Patches not applied, wrong exe copied back, or different exe version |
| Boots but silent / no radio | Merge `Sound\radio\` (and missing `Sound\` WAVs) |
| Missing or low-quality intros/city movies | Merge CD-only `Smk\` files (`*_b.smk`, etc.) |
| Help / F1 broken | Copy `help\` |
| Patch script rejects MD5 | Not Classics 1.0.1.4 — find the byte patterns manually or use `-Force` only after verifying them |

---

## Legal note

For adapting a lawfully owned copy so it remains usable on your machine when the optical drive has failed. Keep your original media; do not redistribute game files or patched executables.
