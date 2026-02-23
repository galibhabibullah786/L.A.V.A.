# ==============================================================================
# MODULE: SEIZURE (Volatile Data Capture)
# MISSION: Process Ghosting and Network Triage
# ==============================================================================

echo "[*] INITIATING SEIZURE MODULE..." | tee -a "${LOG_FILE}"

# Create specific directories for this evidence
readonly PROC_DIR="${OUTPUT_DIR}/processes"
readonly NET_DIR="${OUTPUT_DIR}/network"
mkdir -p "${PROC_DIR}" "${NET_DIR}"

# ------------------------------------------------------------------------------
# OPERATION 1: NETWORK TRIAGE
# Maps active connections to PIDs.
# ------------------------------------------------------------------------------
echo "[*] Capturing active network connections..." | tee -a "${LOG_FILE}"
# ss flags: -t (tcp), -u (udp), -p (processes), -n (numeric IPs, no DNS resolution - DNS takes time and leaves traces!)
ss -tupn > "${NET_DIR}/active_connections.txt"

# ------------------------------------------------------------------------------
# OPERATION 2: PROCESS GHOSTING
# Captures environ and maps for every running process.
# ------------------------------------------------------------------------------
echo "[*] Commencing Process Ghosting..." | tee -a "${LOG_FILE}"

# Loop through all directories in /proc that are purely numbers (PIDs)
for pid_dir in /proc/[0-9]*; do
  # Extract just the number from the path
  pid=$(basename "${pid_dir}")

  # -d Test operator for "is it a directory?"
  if [[ -d "${pid_dir}" ]]; then
    # Create a folder for this specific PID
    pid_out="${PROC_DIR}/${pid}"
    mkdir -p "${pid_out}"

    # Grab Command Line (What started it?)
    # tr translates null bytes (\0) to newlines (\n)
    # -r for "is the file readable by the current user?"
    if [[ -r "${pid_dir}/cmdline" ]]; then
      cat "${pid_dir}/cmdline" 2>/dev/null | tr '\0' '\n' > "${pid_out}/cmdline.txt" || true
    fi

    # Grab Environment Variables (Process Ghosting)
    if [[ -r "${pid_dir}/environ" ]]; then
      cat "${pid_dir}/environ" 2>/dev/null | tr '\0' '\n' > "${pid_out}/environ.txt" || true
    fi

    # Grab Memory Maps
    if [[ -r "${pid_dir}/maps" ]]; then
      cat "${pid_dir}/maps" > "${pid_out}/maps.txt" 2>/dev/null || true
    fi
  fi
done

echo "[+] Seizure Module Complete." | tee -a "${LOG_FILE}"
