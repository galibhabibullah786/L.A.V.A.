#!/bin/bash
# ==============================================================================
# PROJECT L.A.V.A. (Linux Automated Volatile-artifact Analyzer)
# AUTHOR: MD. Habibullah Galib
# DATE: $(date +%Y-%m-%d)
# MISSION: Collect volatile data adhering to RFC 3227 order of volatility.
# ==============================================================================

# STRICT MODE
set -euo pipefail

# GLOBAL VARIABLES
# Use ISO 8601 timestamps. Ambiguity is the enemy of forensics.
readonly CASE_ID="CASE_$(date +%Y%m%d_%H%M%S)"
readonly OUTPUT_DIR="./output/${CASE_ID}"
readonly LOG_FILE="${OUTPUT_DIR}/mission_log.txt"

# PRE-FLIGHT CHECK
# Ensure running as root as normal users can't interrogate kernel
if [[ "${EUID}" -ne 0 ]]; then
  echo "[!] CRITICAL: Script must run as root."
  exit 1
fi

# INITIALIZATION
mkdir -p "${OUTPUT_DIR}"
echo "[*] Mission Start: ${CASE_ID}" | tee -a "${LOG_FILE}" # tee (instead of >>) for showing the output on console as well
echo "[*] Output Directory Secured: ${OUTPUT_DIR}" | tee -a "${LOG_FILE}"

# MODULE LOADER
echo "[*] Loading Modules..." | tee -a "${LOG_FILE}"
source ./modules/seizure.sh
source ./modules/chronos.sh
source ./modules/integrity.sh

echo "[+] Mission Complete. Case ${CASE_ID} secured in ${OUTPUT_DIR}."

