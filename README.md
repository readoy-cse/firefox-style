# firefox-style

A custom look for Firefox (Nova design, v162+):

- A subtle **4px** corner radius on tabs and the URL bar (instead of Nova's pill shape)
- Bookmarks shown as **boxes**, the same height as the URL bar and on the same line

Apply it to any Firefox profile on Windows with a **double-click**.

---

## Project structure

```
firefox-style/
├── Apply-Firefox-Style.cmd    <- double-click: pick profiles and apply the style
├── Backup-Firefox-Style.cmd   <- double-click: copy the latest CSS from Firefox into src/
├── README.md
├── .gitattributes             <- keeps line endings correct in git
├── src/
│   └── userChrome.css         <- the style itself (the source of truth)
└── scripts/
    ├── apply.ps1              <- run by Apply-Firefox-Style.cmd
    ├── backup.ps1             <- run by Backup-Firefox-Style.cmd
    └── lib/
        └── profiles.ps1       <- finds profiles and reads their names (read-only)
```

---

## 1. Apply the style (double-click)

1. On a new PC, **open Firefox once and close it** so that a profile exists.
2. Double-click **`Apply-Firefox-Style.cmd`**.
3. A list of profiles appears, for example:

   ```
   [1] readoy@shomvob     style: applied    folder: 5sby2qnc.default-release
   [2] default            style: none       folder: 7ui9zi4v.default
   [3] readoy_UU          style: applied    folder: HLdbZmM7.Profile 2
   [4] readoy.cse         style: none       folder: uMR1u9Yn.Profile 1
   ```

4. Type your choice and press Enter:

   | Input | Result |
   |---|---|
   | `4` | Only profile 4 |
   | `1,4` or `1 4` | Several profiles |
   | `A` | All profiles |
   | `Q` or just Enter | Quit, nothing is changed |

5. **Close Firefox completely and reopen it.**
   If the style does not show: open `about:support` and click **Clear Startup Cache…**

**The `style` column**

| Value | Meaning |
|---|---|
| `applied` | This project's CSS is installed, byte for byte |
| `none` | The profile has no custom CSS |
| `different` | The profile has some other CSS (applying keeps a backup of it) |

---

## 2. From a terminal (optional)

Open PowerShell or CMD in this folder:

```powershell
.\Apply-Firefox-Style.cmd -List                          # only show the list
.\Apply-Firefox-Style.cmd -Name all                      # all profiles
.\Apply-Firefox-Style.cmd -Name readoy.cse               # by profile name
.\Apply-Firefox-Style.cmd -Name "readoy.cse,readoy_UU"   # several profiles
.\Apply-Firefox-Style.cmd -Name "uMR1u9Yn.Profile 1"     # by folder name
```

When arguments are given, the window does not wait for "Press any key", so it can be called from other scripts.

**Exit codes:** `0` = success, `1` = error, `2` = cancelled by the user.

---

## 3. Change the CSS and back it up

1. Edit `src\userChrome.css` in this project and run Apply again,
   **or** edit `chrome\userChrome.css` inside a Firefox profile.
2. If you edited it inside a profile, double-click **`Backup-Firefox-Style.cmd`**.
   It copies the newest `userChrome.css` from your profiles into `src\`.
   To copy from a specific profile instead:

   ```powershell
   .\Backup-Firefox-Style.cmd -Name readoy.cse
   ```

3. Push it to GitHub:

   ```powershell
   git add .
   git commit -m "update firefox style"
   git push
   ```

### Quick tuning (`src\userChrome.css`, top of the file)

| Variable | What it changes |
|---|---|
| `--my-radius` | Corner radius (`0px` = fully square, `4px` = current) |
| `--my-box-border` | Border color of the bookmark boxes |

---

## 4. First upload to GitHub

Create an empty repository on GitHub, then in this folder:

```powershell
git init
git add .
git commit -m "firefox custom style"
git branch -M main
git remote add origin https://github.com/<username>/firefox-style.git
git push -u origin main
```

On a new PC:

```powershell
git clone https://github.com/<username>/firefox-style.git
```

Then double-click `Apply-Firefox-Style.cmd`.

---

## What the script does (safety)

- Copies `src\userChrome.css` to `chrome\userChrome.css` in each selected profile.
- If a profile already has a **different** CSS, it is saved first as `userChrome.css.bak-<date-time>`. Nothing is deleted.
- Adds the setting that enables `userChrome.css` to `user.js` **only once**:
  `toolkit.legacyUserProfileCustomizations.stylesheets = true`.
  Existing lines in `user.js` are kept.
- Safe to run again and again; the result is the same.
- Profile names are read from `profiles.ini` and Firefox's `Profile Groups\*.sqlite`, in read-only mode. If names cannot be read, folder names are shown instead; applying still works.

## Limitations

- **Windows only** (PowerShell 5.1+, Windows 10/11).
- The "Choose a profile" window cannot be styled this way, because it opens before any profile is loaded.
- Firefox Sync does not sync `userChrome.css`, so this repository is the real backup.
- A future Firefox update may rename internal elements, and part of the CSS can stop working. If that happens, fix `src\userChrome.css` and run Apply again.
