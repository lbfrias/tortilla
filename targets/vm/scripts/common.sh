#!/usr/bin/env bash
#
# Common functions for Tortilla VM scripts
# Source this file in other scripts: source "${SCRIPT_DIR}/common.sh"
#

# Prevent double-sourcing
[[ -n "${_TORTILLA_COMMON_SOURCED:-}" ]] && return 0
_TORTILLA_COMMON_SOURCED=1

# ============================================================================
# Logging Functions
# ============================================================================

# Log an informational message with timestamp
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

# Log an error message with timestamp to stderr
log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

# Log a warning message with timestamp
log_warn() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] WARNING: $*" >&2
}

# Print a section header
log_section() {
    echo ""
    echo "=============================================="
    echo "$*"
    echo "=============================================="
    echo ""
}

# ============================================================================
# Architecture Detection
# ============================================================================

# Detect host architecture and return normalized name (amd64 or arm64)
detect_arch() {
    local arch
    arch=$(uname -m)
    case "${arch}" in
        x86_64)
            echo "amd64"
            ;;
        arm64|aarch64)
            echo "arm64"
            ;;
        *)
            log_error "Unsupported architecture: ${arch}"
            return 1
            ;;
    esac
}

# ============================================================================
# VM Naming & Calculation
# ============================================================================

# Generate VM name from prefix and index
# Usage: get_vm_name 1  # Returns: tortilla-node-1
get_vm_name() {
    local index="$1"
    echo "${VM_NAME_PREFIX:-tortilla-node}-${index}"
}

# Calculate SSH port for a given VM index
# Usage: get_ssh_port 1  # Returns: 2210 (default)
get_ssh_port() {
    local index="$1"
    echo $((${VM_SSH_PORT_START:-2210} + index - 1))
}

# Calculate internal IP for a given VM index
# Usage: get_vm_ip 1  # Returns: 192.168.100.11 (default)
get_vm_ip() {
    local index="$1"
    echo "${VM_INTERNAL_IP_PREFIX:-192.168.100}.$((10 + index))"
}

# ============================================================================
# Validation Functions
# ============================================================================

# Check if VirtualBox is installed
require_virtualbox() {
    if ! command -v VBoxManage &>/dev/null; then
        log_error "VBoxManage not found. Please install VirtualBox."
        return 1
    fi
}

# Check if a VM exists
vm_exists() {
    local vm_name="$1"
    VBoxManage showvminfo "${vm_name}" &>/dev/null
}

# Get VM state (running, poweroff, etc.)
get_vm_state() {
    local vm_name="$1"
    VBoxManage showvminfo "${vm_name}" --machinereadable 2>/dev/null | \
        grep -E "^VMState=" | cut -d'"' -f2
}

# Check if base VDI exists for current architecture
require_base_vdi() {
    local arch
    arch=$(detect_arch) || return 1
    
    local base_vdi="${CACHE_DIR}/debian-13-${arch}.vdi"
    
    if [[ ! -f "$base_vdi" ]]; then
        log_error "Base VDI not found: $base_vdi"
        log_error "Run download-image.sh first to create the base image."
        return 1
    fi
    
    echo "$base_vdi"
}

# Validate a required argument
require_arg() {
    local name="$1"
    local value="$2"
    
    if [[ -z "$value" ]]; then
        log_error "--${name} is required"
        return 1
    fi
}

# ============================================================================
# Docker Compose Helpers
# ============================================================================

# Check if a Docker container is running
container_running() {
    local container="$1"
    local compose_file="${2:-docker-compose.yml}"
    
    docker compose -f "${compose_file}" ps "${container}" 2>/dev/null | grep -q "running"
}

# ============================================================================
# Path Utilities
# ============================================================================

# Get the absolute path to the VM directory (targets/vm)
get_vm_dir() {
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[1]:-${BASH_SOURCE[0]}}")" && pwd)"
    cd "${script_dir}/.." && pwd
}

# Get the absolute path to the repository root
get_repo_root() {
    local vm_dir
    vm_dir="$(get_vm_dir)"
    cd "${vm_dir}/../.." && pwd
}
