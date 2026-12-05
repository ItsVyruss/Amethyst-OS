# Amethyst v1.0.5 — overnight stability audit and QA (2026-12-04)

**No functional testing was done on the host PC** (owner instruction: "do no testing on this pc, i will test on a vm"). Nothing in this report has been executed on Windows. Each item is labelled:

- **VERIFIED (static):** proven by parsing, a validator, or a network lookup. This does not prove the system change works.
- **REVIEWED:** read line by line by hand.
- **UNVERIFIED — needs VM:** runtime behaviour that only a VM run can confirm. Everything that changes the system is in this category.

Not published. Release title when published: `v1.0.5`, asset: `Amethyst.OS.apbx`.

## 1. Overall health

| Area | State |
|---|---|
| Package build | `dist/Amethyst.OS.apbx`: 43 files, 7z integrity test OK |
| Syntax | 15/15 `.ps1` parse with 0 errors; 38/38 PowerShell commands embedded in YAML parse with 0 errors |
| Playbook structure | Validator: 0 errors, 0 warnings (≤4 options per page, option names, catalog ↔ playbook.conf, YAML tags, referenced scripts exist) |
| Encoding | Every script/task file is pure ASCII, so there is no Windows PowerShell 5.1 ANSI/UTF-8 mis-read risk. Line endings normalised to CRLF |
| Download sources | All 5 installer sources resolve and every asset regex matches the current release (checked 2026-12-04) |
| Runtime behaviour | **UNVERIFIED — needs VM** |

Before this audit, static analysis found **no blocker** in the files already reworked for v1.0.5. The audit found **3 real stability risks**, **1 hardening gap in the restore point step**, and **3 lower-risk issues**. All are fixed below.

## 2. Build results

```
7z a -t7z -mx=5 -p"malte" dist/Amethyst.OS.apbx playbook.conf playbook.png Configuration Executables Images
7z t  -> OK, 43 files, 8 folders, 5.58 MB
```
`_snapshots/` is not packaged. Also in `dist/`: `RestorePoint-Diag.ps1` (to run in the VM on its own) and `Measure.ps1`.

## 3. Issues found, root cause and fix

| # | Severity | Issue | Root cause | Fix | Verification |
|---|---|---|---|---|---|
| 1 | **High** | The PC could be left **with no web browser** | `components.yml` always removes Edge. If the browser download failed, or "Install a Browser" was unticked, nothing replaced it, and the playbook simply continued. | New `Executables/Check-Browser.ps1` (read-only), run at the end of `software.yml` with `handleExitCodes {1: halt}`. It looks for a registered non-Edge browser, with a fallback scan for its executable. If none is found, the playbook stops **before** Edge removal, with a clear log message. At that point only the backup, restore point and installs have run. | Parse OK; REVIEWED; **UNVERIFIED — needs VM** (checklist 15) |
| 2 | **High** | `fsutil behavior set disableencryption 1` | It disables EFS, which makes EFS-encrypted files unreadable, for no RAM or performance benefit. | Removed from `ntfs.yml` (with a comment). The value is no longer touched. `Restore.ps1` still restores the original from `values.json`. | Validator OK; REVIEWED |
| 3 | **High** | Computer renamed even on domain- or Entra ID-joined PCs | No join check before `Rename-Computer` | `branding.yml`: skips when `Win32_ComputerSystem.PartOfDomain` is true or `dsregcmd /status` shows `AzureAdJoined : YES` | Embedded-command parse OK; **UNVERIFIED — needs VM** (checklist 16) |
| 4 | **High** (reported by owner) | Restore point fails with "invalid parameter" on 26H2 build 26300.9974 | Not yet known; it can only be pinned down in the VM. Likely causes from code review: (a) the volume has no shadow storage association when `Enable-ComputerRestore` runs (a known E_INVALIDARG source on VM disks); (b) a failed `Enable-ComputerRestore` aborted the whole attempt even when protection was already on; (c) the description contained `:`; (d) the message may come from AME Wizard's own restore point step, not from `Backup.ps1`. | `Backup.ps1`: shadow storage is set up **before** enabling protection and re-checked after. The Enable failure (cmdlet, then WMI) no longer aborts: creation is still attempted. The label is now `Amethyst before playbook yyyy-MM-dd HHmm`, with no colon. A free-space warning was added. Errors now log the exception type, HRESULT, ErrorId and inner exceptions. On failure it writes `C:\AmethystBackup\RestorePoint-Diag.txt` (registry, policy, services, shadow storage, VSS writers, existing points, SR/VSS events). New stand-alone `RestorePoint-Diag.ps1` (read-only; `-TryCreate` runs each step separately). | Parse OK; REVIEWED; **UNVERIFIED — needs VM** (checklist 14) |
| 5 | Medium | One network error fails an install | A single `Invoke-WebRequest` with no retry and no timeout | `Install.ps1`: 3 attempts (5 s and 10 s back-off), 300 s timeout per attempt | Parse OK; **UNVERIFIED — needs VM** |
| 6 | Medium | Downloaded VC++ runtimes were run without a signature check | The signature was only logged | `Install.ps1 -RequireSigner`; VC++ x64/x86 must be `Valid` and signed by `Microsoft Corporation`. Not applied to Brave, 7-Zip, Helium or LibreWolf, because their signer names could not be confirmed without downloading the files. | Parse OK; **UNVERIFIED — needs VM** (checklist 17) |
| 7 | Low | `Amethyst-Tweaks.cmd` had LF-only line endings | Written with LF; cmd.exe label lookup is unreliable in LF files | Converted to CRLF. The file has no labels, so this was a latent problem, not an active bug. All other scripts were already CRLF; splices made during this session were normalised back to CRLF. | Byte count verified |

## 4. Every modified file in this audit

| File | Change |
|---|---|
| `Configuration/tasks/ntfs.yml` | Removed `disableencryption 1` |
| `Configuration/tasks/branding.yml` | Domain / Entra ID check before rename |
| `Configuration/tasks/software.yml` | VC++ `-RequireSigner`; new browser gate step |
| `Executables/Backup.ps1` | Restore point section rewritten (issue 4); `RestorePoint-Diag.ps1` added to the backup copy list |
| `Executables/Install.ps1` | Retries, timeout, `-RequireSigner` |
| `Executables/Check-Browser.ps1` | **New** |
| `Executables/RestorePoint-Diag.ps1` | **New** (also copied to `dist/`) |
| `Executables/Restore.ps1`, `Executables/Restore-Offline.cmd` | Comment text only: new restore point name |
| `Executables/Amethyst-Tweaks.cmd` | CRLF line endings |
| Other `.ps1` / `.yml` | Line endings only, back to CRLF; no content change |
| `AMETHYST-v1.0.5.md`, `AUDIT-AND-TESTING.md` | Changelog rows, new restore point name, checklist items 14–17 |
| `dist/Amethyst.OS.apbx` | Rebuilt |

The pre-audit state is preserved in `_snapshots/pre-audit-2026-12-04/`. No file was deleted except the rebuilt `dist/Amethyst.OS.apbx`, whose previous version is in the snapshot.

## 5. Testing performed (triple verification)

| Pass | What was done | Result |
|---|---|---|
| 1 — static inspection | Every task YAML and every script read: `main`, `PIS`, `software`, `appx`, `branding`, `components`, `files`, `features`, `ntfs`, `wallpaper`, `registry`, `services`, `scheduled`, `power`, `TB`, `tweaks`; all `Executables/*` | Issues 1–7 found |
| 2 — functional | **Not possible on the host by instruction.** Instead: PowerShell `Parser.ParseFile` on all scripts; `Parser.ParseInput` on every YAML-embedded command, after YAML decoding (which also checks that no `"` breaks AME's `-C "..."` wrapper); validator; ASCII/BOM scan; CRLF byte counts; checks that referenced scripts exist; HEAD/API lookups of all download URLs and assets; 7z build and test. | All pass. **All runtime behaviour is UNVERIFIED.** |
| 3 — regression review | Unified diff of every changed file against the snapshot, re-read by hand. Checked: halt paths (only `PIS` exit 1 and the browser gate exit 1), fail-safe of the gate (a crash also exits non-zero and halts), idempotence on a re-run (the gate passes once a browser exists; restore point frequency restored in `finally`), and no new double quotes in `!powerShell` commands. | No regressions found |

## 6. Remaining issues (not changed — decide after the VM run)

- **Restore point root cause is still open.** The hardening may fix it, but that cannot be confirmed without the VM. Needed from the VM: the `[RestorePoint]` lines from `Amethyst-Apply.log`, plus `RestorePoint-Diag.txt` and the `RestorePoint-Diag.ps1 -TryCreate` report. Also: does the "invalid parameter" box appear in **AME Wizard's own UI before the playbook starts**? If so, it is AME's restore point, not ours.
- `pow.bat` (Amethyst plan, plugged-in only): never sleep, minimum CPU state 100%, and no core parking. On laptops that run plugged in this means more heat and fan noise. Kept as the existing design; battery settings are untouched.
- `EDGE.bat` / `components.yml` delete EdgeUpdate. The WebView2 runtime stays installed but stops getting updates through EdgeUpdate. Kept: this is the original design, and WebView2 still works.
- `network.bat` sets `*InterruptModeration 0` and `*NumRssQueues 2`, which lowers latency but raises CPU use. It is opt-out through the `network-tweaks` checkbox.
- Not yet checked in AME itself: the meaning of `IsRequired="true"` on the "Install a Browser" page. The browser gate makes this safe either way.
- The Brave, 7-Zip, Helium and LibreWolf installers are run without a signer check. Only the signature status is logged.

## 7. VM tests required

`AMETHYST-v1.0.5.md` §8, steps 1–17. Items 14–17 are new and cover this audit's changes. The minimum before publishing is steps 3–7, 9 and 14–15 on 26H2 (26300).

## 8. Changes deliberately avoided for stability

- No direct `ConfigureStartPins` write, no VBS/HVCI or mitigation changes, and no paging/compression changes (see `AMETHYST-v1.0.5.md` §3).
- **Signer enforcement only for Microsoft VC++.** Enforcing an unconfirmed signer name for the other installers could halt valid installs.
- The restore point step does not write `SPP\Clients` or other undocumented System Restore registry values directly.
- `Check-Browser.ps1` never installs anything on its own; it only stops the playbook.
- Nothing in `pow.bat` or `network.bat` was retuned without measurements.
