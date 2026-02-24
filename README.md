# 🌋 PROJECT L.A.V.A.

**Linux Automated Volatile-artifact Analyzer**

[![Bash](https://img.shields.io/badge/Script-Bash-4EAA25.svg)](#)
[![Status](https://img.shields.io/badge/Status-Weaponized-red.svg)](#)
[![License](https://img.shields.io/badge/Clearance-Top_Secret-black.svg)](#)
[![Style](https://img.shields.io/badge/Style-Google_Shell-blue.svg)](#)

---

## 📌 1. MISSION STATEMENT

In modern cyber warfare, attackers do not just leave files on a disk;
they live in the system's memory (RAM). When a breach is suspected,
rebooting the system is a fatal mistake — it destroys the most
critical evidence.

**L.A.V.A.** is a high-speed, automated tactical incident response
framework designed to adhere strictly to the **RFC 3227 Order of
Volatility**. It "freezes" the current state of a compromised Linux
OS, extracting volatile telemetry, reconstructing a "War Timeline",
and sealing the evidence in an encrypted, court-admissible Black Box.

All scripts follow the
[Google Shell Style Guide](https://google.github.io/styleguide/shellguide.html)
and incorporate military-grade security practices aligned with:

- **NIST SP 800-86** — Guide to Integrating Forensic Techniques
- **NIST SP 800-63B** — Digital Identity / Memorized Secret Guidelines
- **NIST SP 800-132** — PBKDF2 Recommendations
- **FIPS 180-4** — Secure Hash Standard (SHA-256)
- **FIPS 140-2** — Cryptographic Module Standard
- **DoD 5220.22-M** — Sanitization and Secure Cleanup

---

## 📂 2. PROJECT STRUCTURE

    LAVA/
    ├── lava_main.sh              # Headless triage runner
    ├── lava_main_ui.sh           # Visual Command Center (TUI)
    ├── modules/
    │   ├── seizure.sh            # Volatile artifact extraction
    │   ├── chronos.sh            # Timeline reconstruction & log analysis
    │   └── integrity.sh          # Hashing, encryption, and evidence sealing
    └── output/
        ├── CASE_<ID>/            # Per-case collected artifacts
        ├── <CASE_ID>_archive.tar.gz.enc       # Encrypted Black Box
        └── <CASE_ID>_archive.tar.gz.enc.sha256 # Transport hash

> **Note:** Encrypted archives are written **outside** the collected
> evidence directory to prevent tar read-while-write race conditions.

---

## ⚙️ 3. OPERATIONAL ARCHITECTURE

L.A.V.A. is built on a modular engine divided into specialized cells:

### A. The Seizure Module (`seizure.sh`)

- **Process Ghosting:** Iterates through the virtual `/proc`
  filesystem to capture environment variables (`environ`),
  command-line arguments (`cmdline`), and memory maps (`maps`)
  of every running process. Null bytes are automatically translated
  for human readability.
- **Network Triage:** Utilizes `ss` (Socket Statistics) to instantly
  map active TCP/UDP connections directly from kernel space,
  bypassing DNS resolution to maintain operational security.
- **Defensive Reads:** All `/proc` file access is guarded with
  `-r` (readability) checks and `||` true fault tolerance to
  handle processes that vanish mid-collection.

### B. The Chronos Module (`chronos.sh`)

- **Metadata Scraper:** Executes a "Deep Walk" across the filesystem
  (`find -mtime`) to locate files modified within the incident
  window (last 24 hours), avoiding network mounts (`-xdev`).
- **Log Aggregation:** Slices through `/var/log/auth.log` and
  `secure` to extract indicators of compromise (IoCs) such as
  failed brute-force attempts and unauthorized sudo privilege
  escalations.

### C. The Integrity Module (`integrity.sh`)

- **Chain of Custody:** Generates **SHA-256** (FIPS 180-4)
  cryptographic hashes for all extracted artifacts to prove
  non-tampering. The hash manifest is written via a temporary
  file to prevent self-inclusion inconsistencies.
- **Passphrase Security:**
  - Minimum 12 characters enforced with complexity requirements
    (uppercase, lowercase, digit, special character) per
    NIST SP 800-63B.
  - Separate entry and confirmation phases, each with a maximum
    of 3 attempts.
  - Shell history is disabled and core dumps are suppressed
    during passphrase entry.
  - Passphrases are overwritten with random data and unset
    immediately after use (DoD 5220.22-M).
  - Passphrases are passed to openssl via file descriptor
    (fd:3), never via command-line arguments visible in ps.
- **The Black Box:** Compresses evidence into a `tar.gz` archive
  and encrypts using **AES-256-CBC** with **PBKDF2** key
  derivation (100,000 iterations) via `openssl`.
- **Transport Verification:** The encrypted archive is hashed
  and self-verified with `sha256sum --check`. All output files
  are set to `chmod 400` (read-only, owner-only).
- **Secure Cleanup:** A `trap` on `EXIT INT TERM HUP` ensures
  passphrase variables are wiped even on unexpected termination.

---

## 🎛️ 4. THE VISUAL COMMAND CENTER (`lava_main_ui.sh`)

L.A.V.A. features a Terminal User Interface (TUI) built with the
dialog utility, allowing operators to execute complex triage
under high-stress conditions without relying on a GUI.

**Operational Modes:**

1. **Flush into Thumb-Drive:** Scans for mounted USB drives and
   writes a deployable L.A.V.A. payload to it. Generates an
   install_autorun.sh script that leverages Linux **udev rules**
   to trigger L.A.V.A. automatically on next USB insertion.
2. **Analysis Mode:** Detects weaponized USBs, lists encrypted
   cases, decrypts them in a volatile `/tmp` directory using
   secure file-descriptor passphrase handling, and interactively
   displays the compromised system's timeline.
3. **Permanently Store Evidence:** Allows bulk selection of
   encrypted cases via checklist and extracts them securely to a
   designated forensics analysis path.

**Security Hardening in the TUI:**

- All dialog selections are stored in a mktemp file that is
  cleaned up via trap on exit.
- Menu options are built using proper bash arrays to prevent
  word-splitting vulnerabilities.
- File iteration uses `while IFS= read -r` instead of
  `for x in $(find ...)` to handle filenames with spaces.
- Passphrase variables are overwritten and unset after each
  operation.

---

## 🚀 5. RULES OF ENGAGEMENT (DEPLOYMENT)

### Prerequisites

| Requirement    | Details                                      |
|----------------|----------------------------------------------|
| **OS**         | Linux (Debian/Ubuntu/RHEL/Arch)              |
| **Privileges** | root (UID 0) — kernel access is mandatory    |
| **Shell**      | Bash 4.3+ (required for printf -v nameref)   |
| **Tools**      | bash, tar, openssl, dialog, ss, find, sha256sum |

### Standard Execution (Headless)

For immediate, silent triage without the UI:

```sh
sudo chmod +x lava_main.sh
sudo ./lava_main.sh
```
    
### Command Center Execution (TUI)

To launch the interactive dashboard and weaponization suite:

```sh
sudo apt-get install dialog  # If not already present
sudo chmod +x lava_main_ui.sh
sudo ./lava_main_ui.sh
```
    
### Target Auto-Execution (BadUSB via udev)

1. Use the Command Center (Option 1) to flush L.A.V.A. to a USB.
2. Mount the USB on the **target** system.
3. Run the installer to arm the udev rule:

```sh
sudo ./LAVA/install_autorun.sh
```
        
4. On all subsequent insertions of that USB drive, L.A.V.A. will
   execute silently in the background and dump encrypted evidence
   onto the drive.

---

## 🔐 6. DECRYPTION PROTOCOL

If manual decryption of the Black Box is required outside of the
Command Center:

```sh
openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
  -pass fd:3 3<<<'YOUR_PASSPHRASE' \
  -in CASE_ID_archive.tar.gz.enc \
  | tar -xzf - -C /path/to/extraction/
```

> **Important:**
>
> - Use `fd:3` instead of `pass:` to avoid exposing the passphrase
>   in `ps aux` output.
> - The `-iter 100000` flag **must** match the iteration count used
>   during encryption.
> - Validate the `.sha256` hash manifest against the encrypted
>   archive **before** decryption:
> ```sh
>       sha256sum --check CASE_ID_archive.tar.gz.enc.sha256
> ```
> 
> 

---

## 🛡️ 7. SECURITY STANDARDS COMPLIANCE

| Control                          | Standard           | Implementation                     |
|----------------------------------|--------------------|-------------------------------------|
| SHA-256 artifact hashing         | FIPS 180-4         | `sha256sum` on all collected files    |
| AES-256-CBC encryption           | NIST SP 800-38A    | `openssl enc -aes-256-cbc`            |
| PBKDF2 key derivation            | NIST SP 800-132    | `-pbkdf2 -iter 100000`               |
| Passphrase complexity            | NIST SP 800-63B    | 12+ chars, mixed complexity         |
| Passphrase memory sanitization   | DoD 5220.22-M      | Random overwrite + unset            |
| Process-list passphrase hiding   | CWE-214            | `fd:3` file descriptor passing        |
| Core dump suppression            | CWE-528            | `ulimit -c 0` during input            |
| Shell history suppression        | OPSEC              | `set +o history` during input          |
| File permission hardening        | Least Privilege    | `chmod 400` on all output              |
| Forensic integrity               | NIST SP 800-86     | RFC 3227 order of volatility         |

---

## ⚠️ 8. DISCLAIMER

This toolkit was developed for legitimate Incident Response (IR)
and authorized digital forensics. The udev auto-execution features
behave similarly to "BadUSB" attacks and should **only** be deployed
on infrastructure where you have explicit, documented authorization.
Misuse of this tool may violate international cyber laws including
but not limited to the Computer Fraud and Abuse Act (CFAA) and the
Computer Misuse Act (CMA).

---

## 📜 9. LICENSE

This project is classified under restricted distribution.
Unauthorized reproduction, deployment, or modification without
written authorization is prohibited.
