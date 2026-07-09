#!/usr/bin/env bash
#
# Create all VMs for Tortilla lab environment
# Usage: create-vms.sh
#
set -euo pipefail

# Get script directory and source config
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${VM_DIR}/config.sh"

# Track created VMs for summary
declare -a CREATED_VMS=()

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

# Detect architecture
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
            exit 1
            ;;
    esac
}

# Ensure base image exists
ensure_base_image() {
    local arch
    arch=$(detect_arch)
    local base_vdi="${CACHE_DIR}/debian-13-${arch}.vdi"
    
    if [[ ! -f "$base_vdi" ]]; then
        log_section "Base image not found, downloading..."
        "${SCRIPT_DIR}/download-image.sh"
    else
        log "Base image found: $base_vdi"
    fi
}

# Create a single VM (wrapper around create-vm.sh)
create_single_vm() {
    local name="$1"
    local ssh_port="$2"
    local vm_ip="$3"
    
    log_section "Creating VM: ${name}"
    
    if VBoxManage showvminfo "$name" &>/dev/null; then
        local vm_state
        vm_state=$(VBoxManage showvminfo "$name" --machinereadable | grep -E "^VMState=" | cut -d'"' -f2)
        
        if [ "$vm_state" = "poweroff" ]; then
            log "VM '$name' is powered off, starting..."
            VBoxManage startvm "$name" --type headless
        else
            log "VM '$name' already exists and is ${vm_state}, skipping..."
        fi
        
        CREATED_VMS+=("${name}|${ssh_port}|${vm_ip}")
        return 0
    fi
    
    "${SCRIPT_DIR}/create-vm.sh" --name "$name" --ssh-port "$ssh_port" --vm-ip "$vm_ip"
    
    CREATED_VMS+=("${name}|${ssh_port}|${vm_ip}")
}

# Wait for all VMs to be SSH-ready
wait_for_all_vms() {
    log_section "Waiting for SSH connectivity on all VMs..."
    
    local timeout=300
    local all_ready=true
    
    for vm_info in "${CREATED_VMS[@]}"; do
        IFS='|' read -r name ssh_port vm_ip <<< "$vm_info"
        log "Checking SSH on $name (localhost:$ssh_port)..."
        
        if ! "${SCRIPT_DIR}/wait-for-ssh.sh" "localhost" "$ssh_port" "$timeout"; then
            log_error "Failed to connect to $name (localhost:$ssh_port)"
            all_ready=false
        fi
    done
    
    if [[ "$all_ready" == "false" ]]; then
        log_error "Some VMs did not become SSH-ready in time"
        return 1
    fi
    
    log "All VMs are SSH-ready!"
}

# Print summary
print_summary() {
    log_section "Tortilla Lab VM Summary"
    
    echo "Configuration:"
    echo "  VM Count:            $VM_COUNT"
    echo "  Name Prefix:         $VM_NAME_PREFIX"
    echo "  Internal Network:    $VM_INTERNAL_NET ($VM_INTERNAL_IP_PREFIX.0/24)"
    echo ""
    echo "VM Resources:"
    echo "  CPUs per VM:         $VM_CPUS"
    echo "  Memory per VM:       ${VM_MEMORY_MB}MB"
    echo ""
    echo "Created VMs:"
    echo "  ┌────────────────────────────┬──────────────────┬──────────────────────────┐"
    echo "  │ Name                       │ Internal IP      │ SSH Access               │"
    echo "  ├────────────────────────────┼──────────────────┼──────────────────────────┤"
    
    for vm_info in "${CREATED_VMS[@]}"; do
        IFS='|' read -r name ssh_port vm_ip <<< "$vm_info"
        printf "  │ %-26s │ %-16s │ localhost:%-14s │\n" "$name" "$vm_ip" "$ssh_port"
    done
    
    echo "  └────────────────────────────┴──────────────────┴──────────────────────────┘"
    echo ""
    echo "VM-to-VM Communication:"
    echo "  VMs can reach each other via their internal IPs (${VM_INTERNAL_IP_PREFIX}.x)"
    echo ""
    echo "SSH Access (Username: student, Password: student):"
    
    for vm_info in "${CREATED_VMS[@]}"; do
        IFS='|' read -r name ssh_port vm_ip <<< "$vm_info"
        echo "  ssh -p $ssh_port student@localhost  # $name ($vm_ip)"
    done
    
    echo ""
    echo "Management Commands:"
    echo "  Stop all VMs:    ./run.sh vm-down (from repo root)"
    echo "  VM status:       ./run.sh vm-status"
    echo "  Clean up:        ./run.sh vm-clean"
}

# Main function
main() {
    log_section "Creating Tortilla Lab VMs"
    
    log "Configuration:"
    log "  VM Count:            $VM_COUNT"
    log "  Name Prefix:         $VM_NAME_PREFIX"
    log "  CPUs per VM:         $VM_CPUS"
    log "  Memory per VM:       ${VM_MEMORY_MB}MB"
    log "  Internal Network:    $VM_INTERNAL_NET ($VM_INTERNAL_IP_PREFIX.0/24)"
    log "  SSH Port Start:      $VM_SSH_PORT_START"
    
    # Ensure prerequisites
    ensure_base_image
    
    # Create VMs
    for ((i=1; i<=VM_COUNT; i++)); do
        local name="${VM_NAME_PREFIX}-${i}"
        local ssh_port=$((VM_SSH_PORT_START + i - 1))
        local vm_ip="${VM_INTERNAL_IP_PREFIX}.$((10 + i))"
        
        create_single_vm "$name" "$ssh_port" "$vm_ip"
    done
    
    # Wait for SSH on all VMs
    if [[ ${#CREATED_VMS[@]} -gt 0 ]]; then
        wait_for_all_vms
    fi
    
    # Print summary
    print_summary
    
    log_section "VM creation complete!"
}

# Run main
main "$@"
