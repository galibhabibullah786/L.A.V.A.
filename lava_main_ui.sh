#!/bin/bash
# ==============================================================================
# PROJECT L.A.V.A. - VISUAL COMMAND CENTER v2.0
# AUTHOR: [Your Name]
# MISSION: Weaponization, Deployment, and Triage Analysis
# ==============================================================================

# We use set -u to catch undefined variables.
# We intentionally omit -e because dialog returns non-zero
# exit codes on user cancellation, which is expected behavior.
set -u

# ==============================================================================
# PRE-FLIGHT CHECKS
# ==============================================================================

# Verify root privileges (required for udev rules and device access).
if [[ "${EUID}" -ne 0 ]]; then
  echo "[!] CRITICAL: You must be root to run this command center." >&2
  exit 1
fi

# Ensure dialog is available for the TUI.
if ! command -v dialog &>/dev/null; then
  echo "[!] Installing dialog..." >&2
  apt-get update && apt-get install -y dialog \
    || yum install -y dialog
fi

# ==============================================================================
# GLOBAL VARIABLES
# ==============================================================================

readonly CHOICE_FILE="$(mktemp)"

# Cleanup temp file on any exit.
trap 'rm -f "${CHOICE_FILE}"' EXIT INT TERM HUP

# ==============================================================================
# UTILITY FUNCTIONS
# ==============================================================================

# ------------------------------------------------------------------------------
# Print error messages to stderr.
# Arguments:
#   Error message string.
# ------------------------------------------------------------------------------
err() {
  echo "[!] $*" >&2
}

# ------------------------------------------------------------------------------
# Print informational messages.
# Arguments:
#   Info message string.
# ------------------------------------------------------------------------------
info() {
  echo "[*] $*"
}

# ------------------------------------------------------------------------------
# Print success messages.
# Arguments:
#   Success message string.
# ------------------------------------------------------------------------------
ok() {
  echo "[+] $*"
}

# ==============================================================================
# OPERATION 1: FLUSH TO THUMB-DRIVE
# ==============================================================================

# ------------------------------------------------------------------------------
# Scan for mounted USB drives and copy L.A.V.A. core files
# to the selected thumb-drive. Optionally installs a udev
# autorun rule on the target machine.
# Globals:
#   CHOICE_FILE
# Arguments:
#   None
# ------------------------------------------------------------------------------
flush_to_usb() {
  dialog --infobox "Scanning for mounted removable USB drives..." 5 50
  sleep 2

  # Find removable drives (RM=1) that have a mountpoint.
  local usb_mounts
  usb_mounts="$(
    lsblk -p -r -n -o RM,MOUNTPOINT \
      | awk '$1==1 && $2!="" {print $2}'
  )"

  if [[ -z "${usb_mounts}" ]]; then
    dialog --msgbox \
      "No mounted USB drives found.\nInsert a thumb-drive and mount it first." \
      8 50
    return
  fi

  # Build menu options dynamically.
  # Each entry needs a tag and a description for dialog --menu.
  local menu_options=()
  local mnt
  for mnt in ${usb_mounts}; do
    menu_options+=("${mnt}" "${mnt}")
  done

  dialog --menu "Select Target Thumb-Drive:" 15 50 4 \
    "${menu_options[@]}" 2>"${CHOICE_FILE}"
  if [[ $? -ne 0 ]]; then
    return
  fi

  local target_usb
  target_usb="$(cat "${CHOICE_FILE}")"

  # Copy L.A.V.A core files (excluding UI).
  dialog --infobox "Flashing L.A.V.A. to ${target_usb}..." 5 50
  mkdir -p "${target_usb}/LAVA/modules"
  mkdir -p "${target_usb}/LAVA/output"

  cp ./lava_main.sh "${target_usb}/LAVA/"
  cp ./modules/* "${target_usb}/LAVA/modules/" 2>/dev/null || true

  # Create the udev autorun installer script on the USB.
  cat <<'EOF' >"${target_usb}/LAVA/install_autorun.sh"
#!/bin/bash
# Run this ONCE on the target machine to arm auto-trigger.
echo "ACTION==\"add\", SUBSYSTEM==\"usb\", \
RUN+=\"/bin/bash $(pwd)/lava_main.sh\"" \
  > /etc/udev/rules.d/99-lava-autorun.rules
udevadm control --reload-rules
echo "Autorun Armed. L.A.V.A will execute silently on next insertion."
EOF
  chmod +x "${target_usb}/LAVA/install_autorun.sh"

  dialog --msgbox \
    "FLUSH COMPLETE.\n\n\
Files copied to ${target_usb}/LAVA.\n\n\
To enable auto-trigger on a target,\n\
run install_autorun.sh on the target machine first." \
    12 60
}

# ==============================================================================
# OPERATION 2: ANALYSIS MODE
# ==============================================================================

# ------------------------------------------------------------------------------
# Locate encrypted evidence on USB, decrypt with user-provided
# passphrase, and display the forensic timeline.
# Globals:
#   CHOICE_FILE
# Arguments:
#   None
# ------------------------------------------------------------------------------
analysis_mode() {
  # Search common USB mount points for the LAVA directory.
  local usb_dir
  usb_dir="$(
    find /media /run/media /mnt \
      -name "LAVA" -type d 2>/dev/null \
      | head -n 1
  )"

  if [[ -z "${usb_dir}" ]]; then
    dialog --msgbox "No USB containing L.A.V.A. evidence found." 8 50
    return
  fi

  # Find all encrypted case archives.
  local cases
  cases="$(find "${usb_dir}/output" -name "*.enc" -type f)"

  if [[ -z "${cases}" ]]; then
    dialog --msgbox "No encrypted case files found on USB." 8 50
    return
  fi

  # Build menu from discovered case files.
  local menu_options=()
  local case_file basename
  while IFS= read -r case_file; do
    basename="$(basename "${case_file}")"
    menu_options+=("${case_file}" "${basename}")
  done <<<"${cases}"

  dialog --menu "Select Case for Analysis:" 15 70 6 \
    "${menu_options[@]}" 2>"${CHOICE_FILE}"
  if [[ $? -ne 0 ]]; then
    return
  fi

  local target_case
  target_case="$(cat "${CHOICE_FILE}")"

  # Collect decryption passphrase.
  dialog --passwordbox \
    "Enter Decryption Passphrase for this Case:" \
    8 50 2>"${CHOICE_FILE}"
  if [[ $? -ne 0 ]]; then
    return
  fi

  local passphrase
  passphrase="$(cat "${CHOICE_FILE}")"

  # Decrypt and extract to a temporary analysis directory.
  local analysis_dir="/tmp/lava_analysis_$(date +%s)"
  mkdir -p "${analysis_dir}"

  dialog --infobox "Decrypting and extracting evidence..." 5 50

  # Use fd:3 to avoid exposing passphrase in process list.
  openssl enc -d -aes-256-cbc -pbkdf2 \
    -pass fd:3 3<<<"${passphrase}" \
    -in "${target_case}" \
    | tar -xzf - -C "${analysis_dir}" 2>/dev/null

  if [[ $? -ne 0 ]]; then
    dialog --msgbox \
      "DECRYPTION FAILED. Invalid passphrase or corrupt archive." \
      8 50
    rm -rf "${analysis_dir}"
    return
  fi

  # Display the forensic timeline if available.
  local timeline_file
  timeline_file="$(
    find "${analysis_dir}" -name "modified_files_24h.txt" \
      | head -n 1
  )"

  if [[ -f "${timeline_file}" ]]; then
    dialog --textbox "${timeline_file}" 20 70
  else
    dialog --msgbox \
      "Extraction successful, but no timeline data found." 8 50
  fi

  # Wipe volatile analysis data.
  rm -rf "${analysis_dir}"

  # Clear passphrase from memory.
  passphrase="$(head -c 32 /dev/urandom | base64)"
  unset passphrase
}

# ==============================================================================
# OPERATION 3: PERMANENTLY STORE EVIDENCE
# ==============================================================================

# ------------------------------------------------------------------------------
# Locate encrypted evidence across local output and USB mounts,
# allow the user to select cases, decrypt them, and store
# permanently at a user-specified path.
# Globals:
#   CHOICE_FILE
# Arguments:
#   None
# ------------------------------------------------------------------------------
store_evidence() {
  dialog --inputbox \
    "Enter destination path for permanent storage:" \
    8 60 "/opt/lava_evidence" 2>"${CHOICE_FILE}"
  if [[ $? -ne 0 ]]; then
    return
  fi

  local dest_path
  dest_path="$(cat "${CHOICE_FILE}")"
  mkdir -p "${dest_path}"

  # Search local output and USB mount points for encrypted cases.
  local all_cases
  all_cases="$(
    find ./output /media /run/media \
      -name "*.enc" -type f 2>/dev/null
  )"

  if [[ -z "${all_cases}" ]]; then
    dialog --msgbox "No evidence files found to store." 8 50
    return
  fi

  # Build checklist from discovered case files.
  local checklist_options=()
  local case_file
  while IFS= read -r case_file; do
    checklist_options+=(
      "${case_file}"
      "$(basename "${case_file}")"
      "off"
    )
  done <<<"${all_cases}"

  dialog --checklist "Select Cases to Extract and Store:" \
    20 80 10 \
    "${checklist_options[@]}" 2>"${CHOICE_FILE}"
  if [[ $? -ne 0 ]]; then
    return
  fi

  local selected_cases
  selected_cases="$(cat "${CHOICE_FILE}")"

  # Collect decryption passphrase.
  dialog --passwordbox \
    "Enter Passphrase to decrypt selected cases:" \
    8 50 2>"${CHOICE_FILE}"
  if [[ $? -ne 0 ]]; then
    return
  fi

  local passphrase
  passphrase="$(cat "${CHOICE_FILE}")"

  # Strip quotes added by dialog's checklist output.
  selected_cases="$(echo "${selected_cases}" | tr -d '"')"

  # Decrypt and extract each selected case.
  local case_basename
  for case_file in ${selected_cases}; do
    case_basename="$(basename "${case_file}" .tar.gz.enc)"
    mkdir -p "${dest_path}/${case_basename}"

    # Use fd:3 to avoid exposing passphrase in process list.
    openssl enc -d -aes-256-cbc -pbkdf2 \
      -pass fd:3 3<<<"${passphrase}" \
      -in "${case_file}" \
      | tar -xzf - \
          -C "${dest_path}/${case_basename}" 2>/dev/null
  done

  # Clear passphrase from memory.
  passphrase="$(head -c 32 /dev/urandom | base64)"
  unset passphrase

  dialog --msgbox \
    "Selected evidence successfully decrypted and stored in:\n\
${dest_path}" \
    10 60
}

# ==============================================================================
# MAIN MENU
# ==============================================================================

# ------------------------------------------------------------------------------
# Display the main TUI menu and route user selection
# to the appropriate operation function.
# Globals:
#   CHOICE_FILE
# Arguments:
#   Command-line arguments (unused, reserved for future use).
# ------------------------------------------------------------------------------
main() {
  local menu_choice

  while true; do
    dialog --clear \
      --backtitle "L.A.V.A. v2.0 - Tactical Command" \
      --title "MAIN MENU" \
      --menu "Select Operational Mode:" 15 55 4 \
      "1" "Flush into thumb-drive" \
      "2" "Analysis mode" \
      "3" "Permanently store evidence" \
      "4" "Exit" 2>"${CHOICE_FILE}"

    if [[ $? -ne 0 ]]; then
      clear
      exit 0
    fi

    menu_choice="$(cat "${CHOICE_FILE}")"

    case "${menu_choice}" in
      1) flush_to_usb ;;
      2) analysis_mode ;;
      3) store_evidence ;;
      4)
        clear
        ok "Command Center Terminated."
        exit 0
        ;;
    esac
  done
}

main "$@"
