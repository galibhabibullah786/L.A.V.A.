# ==============================================================================
# MODULE: CHRONOS (Timeline Reconstruction)
# MISSION: Metadata Scraping and Log Aggregation
# ==============================================================================

echo "[*] INITIATING CHRONOS MODULE..." | tee -a "${LOG_FILE}"

# Create specific directories for timeline evidence
readonly TIME_DIR="${OUTPUT_DIR}/timeline"
mkdir -p "${TIME_DIR}"

# ------------------------------------------------------------------------------
# OPERATION 1: METADATA SCRAPER
# Deep walk for files modified in the last 24 hours (-mtime -1).
# ------------------------------------------------------------------------------
echo "[*] Scraping filesystem for recently modified files (Last 24h)..." | tee -a "${LOG_FILE}"

# -type f : Only look for files (not directories)
# -mtime -1 : Modified less than 1 day ago
# -xdev : Do not cross mount points (prevents scanning external USBs or weird virtual file systems)
# 2>/dev/null : Hide "Permission denied" errors for files even root can't touch easily
find / -type f -mtime -1 -xdev > "${TIME_DIR}/modified_files_24h.txt" 2>/dev/null || true

# ------------------------------------------------------------------------------
# OPERATION 2: LOG AGGREGATOR
# Parse authentication logs for brute force attacks and privilege escalation.
# ------------------------------------------------------------------------------
echo "[*] Aggregating security and authentication logs..." | tee -a "${LOG_FILE}"

# Note: Ubuntu/Debian use auth.log. RHEL/CentOS use secure. We check which exists.
AUTH_LOG="/var/log/auth.log"
if [[ ! -f "${AUTH_LOG}" ]]; then
  AUTH_LOG="/var/log/secure"
fi

if [[ -f "${AUTH_LOG}" ]]; then
  # 1. Hunt for Failed Logins (Brute Force indicators)
  grep -i "failed password" "$AUTH_LOG" > "${TIME_DIR}/failed_logins.txt" || true

  # 2. Hunt for Sudo Escalation (What the hacker is executing?)
  grep -i "command=" "$AUTH_LOG" > "${TIME_DIR}/sudo_usage.txt" || true

  # 3. Hunt for New User Creations
  grep -i "new user" "$AUTH_LOG" > "${TIME_DIR}/new_users.txt" || true
else
  echo "[!] WARNING: Authentication log not found at standard locations." | tee -a "${LOG_FILE}"
fi

echo "[+] Chronos Module Complete." | tee -a "${LOG_FILE}"
