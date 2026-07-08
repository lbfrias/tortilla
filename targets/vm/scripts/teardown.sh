#!/usr/bin/env bash
#
# Tear down all Tortilla lab VMs and clean up resources
# Usage: teardown.sh [--keep-images] [--remove-network]
#
set -euo pipefail

# Get script directory and source config
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${VM_DIR}/config.sh"

# Defaults
KEEP_IMAGES=false
REMOVE_NETWORK=false

# Track what was cleaned up for summary
declare -a DELETED_VMS=()
declare -a SKIPPED_VMS=()
CLEANED_OUTPUT=false
CLEANED_CACHE=false
REMOVED_NETWORK=""

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --keep-images)
            KEEP_IMAGES=true
            shift
            ;;
        --remove-network)
            REMOVE_NETWORK=true
            shift
            ;;
        -h|--help)
            echo "Usage: $(basename "$0") [OPTIONS]"
            echo ""
            echo "Tear down all Tortilla lab VMs and clean up resources."
            echo ""
            echo "Options:"
            echo "  --keep-images     Preserve base VDI in cache directory"
            echo "  --remove-network  Remove the host-only network (default: keep)"
            echo "  -h, --help        Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            echo "Use --help for usage information" >&2
            exit 1
            ;;
    esac
done

# Logging with timestamps
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

log_section() {
    echo ""
    echo "=============================================="
    echo "$*"
    echo "=============================================="
    echo ""
}

# Check if VM exists
vm_exists() {
    local vm_name="$1"
    VBoxManage showvminfo "${vm_name}" &>/dev/null
}

# Power off VM if running
poweroff_vm() {
    local vm_name="$1"
    log "Powering off VM: ${vm_name}"
    VBoxManage controlvm "${vm_name}" poweroff 2>/dev/null || true
    # Brief wait for shutdown to complete
    sleep 2
}

# Delete VM and all associated files
delete_vm() {
    local vm_name="$1"
    
    if ! vm_exists "${vm_name}"; then
        log "VM does not exist, skipping: ${vm_name}"
        SKIPPED_VMS+=("${vm_name}")
        return 0
    fi
    
    log "Deleting VM: ${vm_name}"
    
    # Power off first (idempotent - ignores errors if not running)
    poweroff_vm "${vm_name}"
    
    # Unregister and delete all associated files
    if VBoxManage unregistervm "${vm_name}" --delete 2>/dev/null; then
        log "Successfully deleted: ${vm_name}"
        DELETED_VMS+=("${vm_name}")
    else
        log_error "Failed to delete VM: ${vm_name}"
        return 1
    fi
}

# Clean up orphaned VirtualBox media entries
cleanup_orphaned_media() {
    log "Cleaning orphaned VirtualBox media entries..."
    
    local cleaned=0
    
    # Get all HDDs registered in VirtualBox that reference tortilla paths
    while IFS= read -r line; do
        if [[ "$line" == UUID:* ]]; then
            current_uuid="${line#UUID:*}"
            current_uuid=$(echo "$current_uuid" | tr -d ' ')
        elif [[ "$line" == Location:* ]]; then
            location="${line#Location:*}"
            location=$(echo "$location" | xargs)  # trim whitespace
            
            # Check if this is a tortilla-related disk
            if [[ "$location" == *tortilla* ]] || [[ "$location" == *"${VM_NAME_PREFIX}"* ]]; then
                # Check if the file still exists
                if [[ ! -f "$location" ]]; then
                    log "Removing orphaned media entry: $location"
                    VBoxManage closemedium disk "$current_uuid" 2>/dev/null || true
                    ((cleaned++)) || true
                fi
            fi
        fi
    done < <(VBoxManage list hdds 2>/dev/null || true)
    
    if [[ $cleaned -gt 0 ]]; then
        log "Cleaned $cleaned orphaned media entries"
    else
        log "No orphaned media entries found"
    fi
}

# Build list of VM names based on config
build_vm_list() {
    local vm_list=()
    
    for i in $(seq 1 "${VM_COUNT}"); do
        vm_list+=("${VM_NAME_PREFIX}-${i}")
    done
    
    echo "${vm_list[@]}"
}

# Clean up output directory
cleanup_output() {
    local output_path="${VM_DIR}/output"
    
    if [[ -d "${output_path}" ]]; then
        local file_count
        file_count=$(find "${output_path}" -type f 2>/dev/null | wc -l | tr -d ' ')
        
        if [[ "${file_count}" -gt 0 ]]; then
            log "Cleaning output directory: ${output_path} (${file_count} files)"
            rm -rf "${output_path:?}"/*
            CLEANED_OUTPUT=true
        else
            log "Output directory is empty: ${output_path}"
        fi
    else
        log "Output directory does not exist: ${output_path}"
    fi
}

# Clean up cache directory
# Preserves VDI (golden image) and .xz (compressed source) for faster rebuilds
# Only deletes intermediate .img files
cleanup_cache() {
    local cache_path="${VM_DIR}/cache"
    
    if [[ -d "${cache_path}" ]]; then
        # Only delete intermediate IMG files, keep VDI (golden image) and .xz
        local img_count vdi_count xz_count
        img_count=$(find "${cache_path}" -name "*.img" -type f 2>/dev/null | wc -l | tr -d ' ')
        vdi_count=$(find "${cache_path}" -name "*.vdi" -type f 2>/dev/null | wc -l | tr -d ' ')
        xz_count=$(find "${cache_path}" -name "*.xz" -type f 2>/dev/null | wc -l | tr -d ' ')
        
        if [[ "${img_count}" -gt 0 ]]; then
            log "Cleaning intermediate IMG files: ${img_count}"
            rm -f "${cache_path}"/*.img
            CLEANED_CACHE=true
        fi
        
        # Report preserved files
        local preserved=""
        [[ "${vdi_count}" -gt 0 ]] && preserved="${vdi_count} golden VDI"
        [[ "${xz_count}" -gt 0 ]] && preserved="${preserved}${preserved:+, }${xz_count} compressed .xz"
        
        if [[ -n "$preserved" ]]; then
            log "Preserved in cache: ${preserved}"
        else
            log "Cache directory is empty"
        fi
    else
        log "Cache directory does not exist: ${cache_path}"
    fi
}

# Remove internal network (no explicit action needed - VirtualBox cleans up unused internal networks)
remove_internal_network() {
    log "Internal networks are automatically cleaned up when no VMs use them"
}

# Print summary
print_summary() {
    log_section "TEARDOWN SUMMARY"
    
    echo "VMs Deleted: ${#DELETED_VMS[@]}"
    for vm in "${DELETED_VMS[@]:-}"; do
        [[ -n "${vm}" ]] && echo "  - ${vm}"
    done
    
    if [[ ${#SKIPPED_VMS[@]} -gt 0 ]]; then
        echo ""
        echo "VMs Skipped (did not exist): ${#SKIPPED_VMS[@]}"
        for vm in "${SKIPPED_VMS[@]:-}"; do
            [[ -n "${vm}" ]] && echo "  - ${vm}"
        done
    fi
    
    echo ""
    echo "Directories:"
    if [[ "${CLEANED_OUTPUT}" == "true" ]]; then
        echo "  - output/: Cleaned"
    else
        echo "  - output/: No action needed"
    fi
    
    if [[ "${KEEP_IMAGES}" == "true" ]]; then
        echo "  - cache/:  Preserved (--keep-images)"
    elif [[ "${CLEANED_CACHE}" == "true" ]]; then
        echo "  - cache/:  Cleaned"
    else
        echo "  - cache/:  No action needed"
    fi
    
    echo ""
    echo "Network:"
    if [[ "${REMOVE_NETWORK}" == "true" ]]; then
        if [[ -n "${REMOVED_NETWORK}" ]]; then
            echo "  - Removed: ${REMOVED_NETWORK}"
        else
            echo "  - No network found to remove"
        fi
    else
        echo "  - Preserved (use --remove-network to delete)"
    fi
    
    echo ""
    log "Teardown complete"
}

# Main execution
main() {
    log_section "TORTILLA LAB TEARDOWN"
    
    log "Configuration:"
    log "  VM count: ${VM_COUNT}"
    log "  Name prefix: ${VM_NAME_PREFIX}"
    log "  Keep images: ${KEEP_IMAGES}"
    log "  Remove network: ${REMOVE_NETWORK}"
    
    # Build list of VMs to delete
    local vm_list
    read -ra vm_list <<< "$(build_vm_list)"
    
    log_section "DELETING VMs"
    
    for vm_name in "${vm_list[@]}"; do
        delete_vm "${vm_name}" || true
    done
    
    log_section "CLEANING VIRTUALBOX REGISTRY"
    
    # Clean up orphaned media entries from VirtualBox
    cleanup_orphaned_media
    
    log_section "CLEANING UP FILES"
    
    # Clean output directory (VDIs, ISOs)
    cleanup_output
    
    # Clean cache directory (unless --keep-images)
    if [[ "${KEEP_IMAGES}" == "false" ]]; then
        cleanup_cache
    else
        log "Preserving cache directory (--keep-images specified)"
    fi
    
    # Remove NAT Network if requested
    if [[ "${REMOVE_NETWORK}" == "true" ]]; then
        log_section "REMOVING NETWORK"
        remove_internal_network
    fi
    
    # Print summary
    print_summary
}

main "$@"
