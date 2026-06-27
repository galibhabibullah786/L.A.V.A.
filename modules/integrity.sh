# ==============================================================================
# MODULE: INTEGRITY (Evidence Protection)
# MISSION: Cryptographic Hashing and Encrypted Archival
# ==============================================================================

readonly HASH_MANIFEST="${OUTPUT_DIR}/chain_of_custody_hashes.txt"
readonly ARCHIVE_BASE="$(dirname "${OUTPUT_DIR}")/${CASE_ID}_archive.tar.gz"
readonly ENCRYPTED_ARCHIVE="${ARCHIVE_BASE}.enc"
readonly MAX_PASSPHRASE_ATTEMPTS=3
readonly MIN_PASSPHRASE_LENGTH=12

# Google recommended handler
# Error handler
err() {
  # $* is Positional Argument
  # expands to all arguments provided
  echo "[!] $*" \
    | tee -a "${LOG_FILE}"
}

# Info handler
info() {
  echo "[*] $*" | tee -a "${LOG_FILE}"
}

# Success handler
ok() {
  echo "[+] $*" | tee -a "${LOG_FILE}"
}

# ------------------------------------------------------------------------------
# Read passphrase with hardened security controls
# Arguments:
#   Prompt message
#   Output variable
# ------------------------------------------------------------------------------
secure_read_passphrase() {
  local prompt="${1}"
  local output_var="${2}"
  local input=""

  # Disable shell history to prevent passphrase leaking into .bash_history
  set +o history 2>/dev/null

  # Disable core dumps to prevent passphrase leaking into crash dumps
  ulimit -c 0 2>/dev/null

  # -r for treat special chars as input
  # -s for silent input
  # -p for prompt message
  read -rs -p "${prompt}" input
  echo >&2  # Newline to stderr (not stdout, to avoid capture)

  # Export to caller via nameref (bash 4.3+) or printf
  printf -v "${output_var}" '%s' "${input}"

  # Overwrite local copy
  input="XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"
  unset input

  # Re-enable history
  set -o history 2>/dev/null
}

# ------------------------------------------------------------------------------
# Enforce minimum security requirements on passphrase
# Globals:
#   MIN_PASSPHRASE_LENGTH
# Arguments:
#   Passphrase
# ------------------------------------------------------------------------------
validate_passphrase_strength() {
  local passphrase="${1}"
  local errors=()

  # Minimum length check
  if (( ${#passphrase} < MIN_PASSPHRASE_LENGTH )); then
    errors+=("Min ${MIN_PASSPHRASE_LENGTH} chars required")
  fi

  # Check for at least one uppercase letter
  # =~ is regular expression match operator
  if [[ ! "${passphrase}" =~ [[:upper:]] ]]; then
    errors+=("Needs uppercase letter")
  fi

  # Check for at least one lowercase letter
  [[ ! "${passphrase}" =~ [[:lower:]] ]] \
    && errors+=("Needs lowercase letter")

  # Check for at least one digit
  [[ ! "${passphrase}" =~ [[:digit:]] ]] \
    && errors+=("Needs digit")

  # Check for at least one special character
  [[ ! "${passphrase}" =~ [^[:alnum:]] ]] \
    && errors+=("Needs special character")

  if (( ${#errors[@]} > 0 )); then
    err "Passphrase requirements not met:"
    for e in "${errors[@]}"; do
      err "  - ${e}"
    done
    return 1
  fi
  return 0
}

# ------------------------------------------------------------------------------
# Securely wipe all sensitive variables from memory
# Arguments:
#   None
# ------------------------------------------------------------------------------
secure_cleanup() {
  local random_overwrite
  random_overwrite="$(head -c 64 /dev/urandom | base64)"

  # Overwrite before unsetting (defense-in-depth)
  archive_pass="${random_overwrite}"
  confirm_archive_pass="${random_overwrite}"
  unset archive_pass confirm_archive_pass random_overwrite
}

# ------------------------------------------------------------------------------
# Generate SHA-256 hashes for every file collected to prove non-tampering
# Globals:
#   OUTPUT_DIR
#   HASH_MANIFEST
# Arguments:
#   None
# ------------------------------------------------------------------------------
collect_hashes() {
  info "Generating SHA-256 hashes for all collected artifacts..."

  # We use find to locate all files (-type f) in our output directory.
  # -exec passes those files into the sha256sum tool.
  # We redirect the output into our manifest file.
  #
  # The > redirection creates or truncates HASH_MANIFEST before find runs,
  # so the manifest file itself might be found and
  # hashed (with empty/partial content), creating an inconsistent record.
  # Write to a temp file first, then move
  local temp_manifest
  temp_manifest=$(mktemp) || {
    err "Cannot create temporary file"
    exit 1
  }

  # Restrict temp file permissions immediately
  chmod 600 "${temp_manifest}"

  find "${OUTPUT_DIR}" -type f \
    ! -name "$(basename "${HASH_MANIFEST}")" \
    ! -name "*.enc" \
    ! -name "*.sha256" \
    -exec sha256sum {} + > "${temp_manifest}" 2>/dev/null

  mv "${temp_manifest}" "${HASH_MANIFEST}"
  ok "Hash manifest created: ${HASH_MANIFEST}"
}

# ------------------------------------------------------------------------------
# Take secure passphrase input for encryption
# Globals:
#   MIN_PASSPHRASE_LENGTH
#   MAX_PASSPHRASE_ATTEMPTS
#   VERIFIED_PASSPHRASE
# Arguments:
#   None
# ------------------------------------------------------------------------------
collect_passphrase() {
  local archive_pass=""
  local passphrase_valid=false
  local attempt

  info "Compressing and encrypting evidence into the Black Box..."
  info "Requirements: Min ${MIN_PASSPHRASE_LENGTH} chars," \
    "upper, lower, digit, special"

  # --- Phase 1: Get a valid passphrase ---
  for (( attempt = 1; attempt <= MAX_PASSPHRASE_ATTEMPTS; attempt++ )); do
    info "Attempt ${attempt}/${MAX_PASSPHRASE_ATTEMPTS}"
    secure_read_passphrase "Enter passphrase: " archive_pass

    # Reject empty input
    if [[ -z "${archive_pass}" ]]; then
      err "Passphrase cannot be empty."
      continue
    fi
    
    # Validate strength
    if validate_passphrase_strength "${archive_pass}"; then
      passphrase_valid=true
      break
    fi
  done

  if [[ "${passphrase_valid}" != true ]]; then
    err "FATAL: No valid passphrase after" \
      "${MAX_PASSPHRASE_ATTEMPTS} attempts."
    exit 1
  fi

  # --- Phase 2: Confirm the passphrase ---
  local confirm_archive_pass=""
  local passphrase_confirmed=false
  local remaining

  for (( attempt = 1; attempt <= MAX_PASSPHRASE_ATTEMPTS; attempt++ )); do
    info "Confirmation ${attempt}/${MAX_PASSPHRASE_ATTEMPTS}"
    secure_read_passphrase "Confirm passphrase: " \
      confirm_archive_pass

    if [[ "${archive_pass}" == "${confirm_archive_pass}" ]]; then
      passphrase_confirmed=true
      break
    fi

    remaining=$(( MAX_PASSPHRASE_ATTEMPTS - attempt ))
    err "Mismatch. ${remaining} attempts remaining."
  done

  if [[ "${passphrase_confirmed}" != true ]]; then
    err "FATAL: Confirmation failed."
    exit 1
  fi

  # Export to global for encryption step
  # (will be wiped immediately after use)
  VERIFIED_PASSPHRASE="${archive_pass}"
  ok "Passphrase accepted and confirmed."
}

# ------------------------------------------------------------------------------
# Compress the output directory with AES-256-CBC + PBKDF2
# Globals:
#   OUTPUT_DIR
#   VERIFIED_PASSPHRASE
#   ENCRYPTED_ARCHIVE
# Arguments:
#   None
# ------------------------------------------------------------------------------
encrypt_evidence() {
  info "Compressing and encrypting evidence..."
  
  # 1. tar -czf - : Creates a gzip tarball and outputs it to standard out (-)
  # 2. -C "./output" "${CASE_ID}" : Changes to the output dir and targets the specific case folder
  # 3. openssl enc -aes-256-cbc -pbkdf2 : Encrypts the stream using AES-256
  tar -czf - \
    -C "$(dirname "${OUTPUT_DIR}")" \
    "$(basename "${OUTPUT_DIR}")" \
    | openssl enc -aes-256-cbc \
        -pbkdf2 \
        -iter 100000 \
        -salt \
        -pass fd:3 3<<<"${VERIFIED_PASSPHRASE}" \
        -out "${ENCRYPTED_ARCHIVE}" 2>/dev/null
  
  # $? expands to the exit status of the most
  # recently executed foreground command or pipeline
  local encrypt_status=$?

  # tar exit codes:
  #   0 = success
  #   1 = some files changed during archiving (warning, not fatal)
  #   2 = fatal error
  if (( encrypt_status > 1 )); then
    err "FATAL: Encryption failed (status ${encrypt_status})"
    rm -f "${ENCRYPTED_ARCHIVE}" 2>/dev/null
    exit 1
  elif (( encrypt_status == 1 )); then
    info "WARNING: Some files changed during archiving (non-fatal)"
  fi

  # Wipe immediately
  secure_cleanup
  VERIFIED_PASSPHRASE=""
  unset VERIFIED_PASSPHRASE

  if (( encrypt_status != 0 )); then
    err "FATAL: Encryption failed (status ${encrypt_status})"
    rm -f "${ENCRYPTED_ARCHIVE}" 2>/dev/null
    exit 1
  fi

  ok "Evidence encrypted successfully: ${ENCRYPTED_ARCHIVE}"
}

# ------------------------------------------------------------------------------
# Hash the encrypted archive for transport verification
# Globals:
#   ENCRYPTED_ARCHIVE
#   HASH_MANIFEST
# Arguments:
#   None
# ------------------------------------------------------------------------------
verify_archive() {
  info "Generating final hash for encrypted archive..."

  sha256sum "${ENCRYPTED_ARCHIVE}" \
    > "${ENCRYPTED_ARCHIVE}.sha256"

  # Verify the hash was written correctly
  if sha256sum --check \
    "${ENCRYPTED_ARCHIVE}.sha256" &>/dev/null; then
    ok "Archive hash verified."
  else
    err "WARNING: Hash verification failed!"
    exit 1
  fi

  # Set restrictive permissions on all output files
  chmod 400 \
    "${ENCRYPTED_ARCHIVE}" \
    "${ENCRYPTED_ARCHIVE}.sha256" \
    "${HASH_MANIFEST}" 2>/dev/null
}

# ------------------------------------------------------------------------------
# The main function
# ------------------------------------------------------------------------------
main() {
  info "INITIATING INTEGRITY MODULE..."

  # Register cleanup on ANY exit (normal, error, interrupt, terminate)
  trap secure_cleanup EXIT INT TERM HUP

  collect_hashes
  collect_passphrase
  encrypt_evidence
  verify_archive

  ok "Integrity Module Complete. Evidence is locked, hashed, and ready for transport."

  # Remove the ouput Case directory
  rm -rf "${OUTPUT_DIR}/*"

  # Move the hash and encrypted tarball inside the case directory
  mv "${ARCHIVE_BASE}.sha256" "${ENCRYPTED_ARCHIVE}" "${OUTPUT_DIR}" 2>/dev/null
}

main "$@" # passing all the command-line arguments to main function
