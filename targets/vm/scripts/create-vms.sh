#!/usr/bin/env bash
#
# Create all VMs for Tortilla lab environment
# Usage: create-vms.sh
#
# Note: This script uses only bash 3.2+ compatible syntax for macOS compatibility.
#       Avoid associative arrays (declare -A) which require bash 4+.
#
set -euo pipefail

# Get script directory and source config + common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${VM_DIR}/config.sh"
source "${SCRIPT_DIR}/common.sh"

# Track created VMs for summary (format: "name|port|ip")
CREATED_VMS=()

# Track VMs created in THIS run (for rollback on failure)
VMS_CREATED_THIS_RUN=()

# Flag to indicate if we're in cleanup mode (prevents recursive cleanup)
CLEANUP_IN_PROGRESS=false

# Track parallel job info (format: "name|pid|port|ip|logfile|statusfile")
VM_JOBS=()
FAILED_VMS=()

# Rollback function - cleans up VMs created during this run
rollback_created_vms() {
    if [[ "$CLEANUP_IN_PROGRESS" == "true" ]]; then
        return 0
    fi
    CLEANUP_IN_PROGRESS=true

    if [[ ${#VMS_CREATED_THIS_RUN[@]} -eq 0 ]]; then
        log "No VMs to roll back"
        return 0
    fi

    log_section "ROLLBACK: Cleaning up VMs created during this run"
    log_error "VM creation failed - rolling back ${#VMS_CREATED_THIS_RUN[@]} VM(s)"

    local rollback_failed=false

    for vm_info in "${VMS_CREATED_THIS_RUN[@]}"; do
        IFS='|' read -r vm_name _ _ <<< "$vm_info"
        log "Rolling back VM: ${vm_name}"

        # Power off VM if running
        if VBoxManage showvminfo "$vm_name" &>/dev/null; then
            VBoxManage controlvm "$vm_name" poweroff 2>/dev/null || true
            sleep 2

            # Unregister and delete
            if VBoxManage unregistervm "$vm_name" --delete 2>/dev/null; then
                log "Successfully rolled back: ${vm_name}"
            else
                log_error "Failed to roll back VM: ${vm_name}"
                rollback_failed=true
            fi
        fi
    done

    if [[ "$rollback_failed" == "true" ]]; then
        log_error "Some VMs could not be rolled back. Manual cleanup may be required."
        log_error "Run: ./run.sh vm-clean"
    else
        log "Rollback complete - system restored to clean state"
    fi
}

# Trap for cleanup on error/interrupt
cleanup_on_failure() {
    local exit_code=$?
    if [[ $exit_code -ne 0 ]]; then
        rollback_created_vms
    fi
    exit $exit_code
}

# Set up trap for ERR and common signals
trap cleanup_on_failure ERR EXIT
trap 'log_error "Interrupted by user"; exit 130' INT TERM

# Check available disk space before creating VMs
check_disk_space() {
    log "Checking available disk space..."
    
    # Get VirtualBox default machine folder
    local vbox_folder
    vbox_folder=$(VBoxManage list systemproperties 2>/dev/null | grep "Default machine folder:" | sed 's/Default machine folder:[[:space:]]*//')
    
    if [[ -z "$vbox_folder" ]]; then
        log_warn "Could not determine VirtualBox machine folder, skipping disk space check"
        return 0
    fi
    
    # Ensure the folder exists for df check (use parent if not)
    local check_path="$vbox_folder"
    while [[ ! -d "$check_path" && -n "$check_path" ]]; do
        check_path=$(dirname "$check_path")
    done
    
    if [[ -z "$check_path" || "$check_path" == "/" ]]; then
        check_path="$HOME"
    fi
    
    # Get available space in MB
    local available_mb
    if [[ "$(uname)" == "Darwin" ]]; then
        # macOS: df outputs 512-byte blocks by default, use -m for MB
        available_mb=$(df -m "$check_path" 2>/dev/null | tail -1 | awk '{print $4}')
    else
        # Linux: df -BM for megabytes, strip M suffix
        available_mb=$(df -BM "$check_path" 2>/dev/null | tail -1 | awk '{print $4}' | tr -d 'M')
    fi
    
    if [[ -z "$available_mb" || ! "$available_mb" =~ ^[0-9]+$ ]]; then
        log_warn "Could not determine available disk space, skipping check"
        return 0
    fi
    
    # Calculate required space: VM_COUNT * VM_DISK_SIZE_MB + 500MB buffer for ISO/temp files
    local iso_buffer_mb=500
    local required_mb=$(( VM_COUNT * VM_DISK_SIZE_MB + iso_buffer_mb ))
    local safety_margin_mb=$(( required_mb * 2 ))
    
    log "  VirtualBox folder:   $vbox_folder"
    log "  Available space:     ${available_mb}MB"
    log "  Required space:      ${required_mb}MB (${VM_COUNT} VMs × ${VM_DISK_SIZE_MB}MB + ${iso_buffer_mb}MB buffer)"
    log "  Recommended space:   ${safety_margin_mb}MB (2× required for safety)"
    
    if [[ "$available_mb" -lt "$required_mb" ]]; then
        log_error "Insufficient disk space! Available: ${available_mb}MB, Required: ${required_mb}MB"
        log_error "Free up space or reduce VM_COUNT/VM_DISK_SIZE_MB"
        return 1
    elif [[ "$available_mb" -lt "$safety_margin_mb" ]]; then
        log_warn "Low disk space! Available: ${available_mb}MB, Recommended: ${safety_margin_mb}MB"
        log_warn "VM creation will proceed, but consider freeing up space for reliable operation"
    else
        log "  Status:              OK (sufficient space available)"
    fi
    
    return 0
}

# Ensure base image exists (uses detect_arch from common.sh)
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
    local silent="${4:-false}"
    
    [[ "$silent" != "true" ]] && log_section "Creating VM: ${name}"
    
    if vm_exists "$name"; then
        local vm_state
        vm_state=$(get_vm_state "$name")
        
        if [ "$vm_state" = "poweroff" ]; then
            [[ "$silent" != "true" ]] && log "VM '$name' is powered off, starting..."
            VBoxManage startvm "$name" --type headless
        else
            [[ "$silent" != "true" ]] && log "VM '$name' already exists and is ${vm_state}, skipping..."
        fi
        
        # Existing VM, not created this run - don't add to rollback list
        return 0
    fi
    
    # This is a new VM - will be tracked for rollback after successful creation
    if [[ "$silent" == "true" ]]; then
        "${SCRIPT_DIR}/create-vm.sh" --name "$name" --ssh-port "$ssh_port" --vm-ip "$vm_ip" 2>&1
    else
        "${SCRIPT_DIR}/create-vm.sh" --name "$name" --ssh-port "$ssh_port" --vm-ip "$vm_ip"
    fi
    
    # Track this VM for rollback on subsequent failures
    VMS_CREATED_THIS_RUN+=("${name}|${ssh_port}|${vm_ip}")
}

# Worker function for parallel VM creation (runs in background)
create_vm_worker() {
    local name="$1"
    local ssh_port="$2"
    local vm_ip="$3"
    local log_file="$4"
    local status_file="$5"
    
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting VM creation: $name" >> "$log_file"
    
    if create_single_vm "$name" "$ssh_port" "$vm_ip" "true" >> "$log_file" 2>&1; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] SUCCESS: $name created" >> "$log_file"
        echo "SUCCESS" > "$status_file"
        exit 0
    else
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] FAILED: $name creation failed" >> "$log_file"
        echo "FAILED" > "$status_file"
        exit 1
    fi
}

# Create VMs in parallel
create_vms_parallel() {
    log_section "Creating VMs in parallel (${VM_COUNT} VMs)"
    
    local temp_dir="${OUTPUT_DIR}/parallel-logs-$$"
    mkdir -p "$temp_dir"
    
    # Start all VM creation jobs in background (uses helper functions from common.sh)
    for ((i=1; i<=VM_COUNT; i++)); do
        local name
        name=$(get_vm_name "$i")
        local ssh_port
        ssh_port=$(get_ssh_port "$i")
        local vm_ip
        vm_ip=$(get_vm_ip "$i")
        local log_file="${temp_dir}/${name}.log"
        local status_file="${temp_dir}/${name}.status"
        
        log "Starting background job for: $name"
        
        # Run worker in background and capture PID
        create_vm_worker "$name" "$ssh_port" "$vm_ip" "$log_file" "$status_file" &
        VM_JOBS+=("${name}|$!|${ssh_port}|${vm_ip}|${log_file}|${status_file}")
    done
    
    log "All ${VM_COUNT} VM creation jobs started, waiting for completion..."
    echo ""
    
    # Wait for all jobs and collect results
    local any_failed=false
    for job_info in "${VM_JOBS[@]}"; do
        IFS='|' read -r name pid ssh_port vm_ip log_file status_file <<< "$job_info"
        
        if wait "$pid"; then
            log "✓ $name created successfully"
            CREATED_VMS+=("${name}|${ssh_port}|${vm_ip}")
            # Track for rollback (new VM created this run)
            if [[ -f "$status_file" ]] && [[ "$(cat "$status_file")" == "SUCCESS" ]]; then
                VMS_CREATED_THIS_RUN+=("${name}|${ssh_port}|${vm_ip}")
            fi
        else
            log_error "✗ $name creation failed"
            FAILED_VMS+=("$name")
            any_failed=true
            # Track partially created VM for rollback
            if vm_exists "$name"; then
                VMS_CREATED_THIS_RUN+=("${name}|${ssh_port}|${vm_ip}")
            fi
            # Show last few lines of log on failure
            if [[ -f "$log_file" ]]; then
                echo "--- Last 10 lines of $name log ---"
                tail -10 "$log_file"
                echo "--- End of log ---"
            fi
        fi
    done
    
    # Cleanup temp logs
    rm -rf "$temp_dir"
    
    echo ""
    if [[ "$any_failed" == "true" ]]; then
        log_error "Some VMs failed to create: ${FAILED_VMS[*]}"
        log "Successfully created: ${#CREATED_VMS[@]}/${VM_COUNT} VMs"
        # Trigger rollback for parallel mode failures
        return 1
    else
        log "All ${VM_COUNT} VMs created successfully!"
    fi
}

# Create VMs sequentially (original behavior)
create_vms_sequential() {
    for ((i=1; i<=VM_COUNT; i++)); do
        local name="${VM_NAME_PREFIX}-${i}"
        local ssh_port=$((VM_SSH_PORT_START + i - 1))
        local vm_ip="${VM_INTERNAL_IP_PREFIX}.$((10 + i))"
        
        # create_single_vm now handles adding to VMS_CREATED_THIS_RUN
        create_single_vm "$name" "$ssh_port" "$vm_ip"
        CREATED_VMS+=("${name}|${ssh_port}|${vm_ip}")
    done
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
    log "  Parallel Creation:   $PARALLEL_VM_CREATION"
    
    # Check disk space before proceeding
    if ! check_disk_space; then
        exit 1
    fi
    
    # Ensure prerequisites
    ensure_base_image
    
    # Create VMs (parallel or sequential based on config)
    if [[ "$PARALLEL_VM_CREATION" == "true" ]]; then
        create_vms_parallel
    else
        create_vms_sequential
    fi
    
    # Wait for SSH on all VMs
    if [[ ${#CREATED_VMS[@]} -gt 0 ]]; then
        wait_for_all_vms
    fi
    
    # Print summary
    print_summary
    
    # Report any failures
    if [[ ${#FAILED_VMS[@]} -gt 0 ]]; then
        log_error "Warning: ${#FAILED_VMS[@]} VM(s) failed to create"
        # Trigger rollback for failed VMs
        return 1
    fi
    
    log_section "VM creation complete!"
    
    # Clear rollback list on success - VMs should persist
    VMS_CREATED_THIS_RUN=()
}

# Run main
main "$@"
