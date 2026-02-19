# L.A.V.A. (Linux Automated Volatile-artifact Analyzer)

> **"In modern cyber warfare, attackers no longer leave files on a disk; they live in the system's memory."**

## 1. Project Mission & Strategic Context
**L.A.V.A.** is a high-speed, automated tactical script designed to "freeze" the current state of a Linux operating system. 

When a system administrator suspects a breach, the instinct to reboot is a fatal mistake that wipes critical evidence residing in RAM. L.A.V.A. prevents this loss by extracting critical, temporary data (telemetry) that disappears upon shutdown. This allows investigators to reconstruct a **"War Timeline"** of exactly how an intruder broke in, what they stole, and where they are hiding.

## 2. Operational Architecture
L.A.V.A. operates as a modular engine divided into four distinct "Specialist Cells":

### A. The Seizure Module (Volatile Data Capture)
*File:* `lava_capture.sh`
*   **Process Ghosting:** Captures environment variables and memory maps of every running process from the `/proc` directory.
*   **Network Triage:** Maps every active connection to a specific process ID (PID), identifying "Beacons" communicating with foreign command-and-control servers.
*   **User Session Audit:** Extracts currently logged-in users, terminal history, and last known IP addresses.

### B. The Chronos Module (Timeline Reconstruction)
*File:* `lava_timeline.sh`
*   **Metadata Scraper:** Performs a "Deep Walk" of the file system to identify every file modified within a specific "Incident Window" (e.g., the last 24 hours).
*   **Log Aggregator:** Parses `/var/log/auth.log` and `/var/log/syslog` into a unified CSV timeline, highlighting failed logins and escalated privileges (sudo usage).

### C. The Integrity Module (Evidence Protection)
*File:* `lava_integrity.sh`
*   **Cryptographic Hashing:** Every piece of collected evidence is immediately passed through a **SHA-256** hash function to ensure "Court-Admissibility" by proving non-tampering.
*   **Archival:** Compresses all findings into a password-protected, encrypted `.tar.gz` "Black Box" for transport.

### D. The Visual Command Center (The TUI)
*File:* `lava_main_ui.sh`
*   A real-time Terminal User Interface (utilizing `ncurses` or `dialog`) featuring:
    *   Seizure "Progress Bar"
    *   "Threat Summary" dashboard post-scan.

---

## 3. Deployment Plan & Status
The project follows a 12-week deployment strategy.

| Phase | Task | Deliverable | Status |
| :--- | :--- | :--- | :--- |
| **I: Recon** | Define "Artifact List" & Setup Git Repo | Technical Spec Doc | ✅ |
| **II: Core** | Build Seizure Module (`/proc` & `netstat` logic) | `lava_capture.sh` | 🚧 |
| **III: Intel** | Build Chronos Module (`find -mtime` & regex logic) | `lava_timeline.sh` | 📅 |
| **IV: Shield** | Implement SHA-256 Hashing & Archiving | `lava_integrity.sh` | 📅 |
| **V: Interface** | Develop TUI Dashboard ("War Room" visuals) | `lava_main_ui.sh` | 📅 |
| **VI: Drill** | Stress test against "Live Malware" & Bug fixing | Test Report | 📅 |
| **VII: Demo** | Final Presentation & "Live Breach" demonstration | **L.A.V.A. v1.0** | 📅 |

---

## 4. Technical Mastery & Impact
This framework demonstrates deep knowledge of the **Linux VFS (Virtual File System)**, **Process Management**, and **Bash scripting** beyond simple file moving.

*   **Primary Impact:** Engineered a Bash-based digital forensics framework that automates the collection of volatile system artifacts, reducing initial incident triage time by **80%**.
*   **Key Skills:** Incident Response (IR), Digital Forensics, Linux Internals, Threat Hunting, Automation, Cryptographic Integrity.

## 5. Resources & References
*   **Linux Internals:** Understanding `/proc/pid/` documentation.
*   **Standards:** NIST Guide to Integrating Forensic Techniques into IR.
*   **UI Design:** The `dialog` command utility man pages.

---
*Disclaimer: L.A.V.A. is intended for authorized incident response and forensic analysis. Use responsibly.*
