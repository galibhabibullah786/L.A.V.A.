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
CASE_ID="CASE_$(date +%Y%m%d_%H%M%S)"
OUTPUT_DIR="./output/${CASE_ID}"
LOG_FILE="${OUTPUT_DIR}/mission_log.txt"

# PRE-FLIGHT CHECK
# Ensure running as root as normal users can't interrogate kernel
if [[ $EUID -ne 0  ]]; then
  echo "[!] CRITICAL: Script must run as root."
  exit 1
fi

# INITIALIZATION
mkdir -p "${OUTPUT_DIR}"
# echo "[*] Mission Start: ${CASE_ID}" | tee -a "${LOG_FILE}"
# echo "[*] Output Directory Secured: ${OUTPUT_DIR}" | tee -a "{$LOG_FILE}"
touch "${LOG_FILE}"
echo "[*] Mission Start: ${CASE_ID}" >>  "${LOG_FILE}"
echo "[*] Output Directory Secured: ${OUTPUT_DIR}" >> "${LOG_FILE}"

# MODULE LOADER
echo "[*] Loading Modules..." | tee -a "$LOG_FILE"
# source ./modules/seizure.sh

echo "[+] Mission Complete. Data secured in ${OUTPUT_DIR}"
