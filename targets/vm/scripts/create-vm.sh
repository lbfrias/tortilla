#!/usr/bin/env bash
#
# Create a single VirtualBox VM for Tortilla lab
# Usage: create-vm.sh --name <name> --ssh-port <port>
#
set -euo pipefail

# Get script directory and source config
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${VM_DIR}/config.sh"

# Default values
VM_NAME=""
SSH_PORT=""
VM_IP=""

# Logging with timestamps
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --name)
            VM_NAME="$2"
            shift 2
            ;;
        --ssh-port)
            SSH_PORT="$2"
            shift 2
            ;;
        --vm-ip)
            VM_IP="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 --name <name> --ssh-port <port> --vm-ip <ip>"
            echo ""
            echo "Options:"
            echo "  --name      VM name (e.g., tortilla-node-1)"
            echo "  --ssh-port  Host port for SSH forwarding (e.g., 2210)"
            echo "  --vm-ip     Static IP for VM on NAT Network (e.g., 10.10.10.11)"
            echo ""
            echo "Example:"
            echo "  $0 --name tortilla-node-1 --ssh-port 2210 --vm-ip 10.10.10.11"
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Validate required arguments
if [[ -z "$VM_NAME" ]]; then
    log_error "--name is required"
    exit 1
fi

if [[ -z "$SSH_PORT" ]]; then
    log_error "--ssh-port is required"
    exit 1
fi

if [[ -z "$VM_IP" ]]; then
    log_error "--vm-ip is required"
    exit 1
fi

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

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    if ! command -v VBoxManage &>/dev/null; then
        log_error "VBoxManage not found. Please install VirtualBox."
        exit 1
    fi
    
    local arch
    arch=$(detect_arch)
    local base_vdi="${VM_DIR}/${CACHE_DIR#./}/debian-13-${arch}.vdi"
    
    if [[ ! -f "$base_vdi" ]]; then
        log_error "Base VDI not found: $base_vdi"
        log_error "Run download-image.sh first to create the base image."
        exit 1
    fi
    
    # Clear stale VirtualBox media references for this VDI
    # This handles UUID mismatches after re-downloading images
    for uuid in $(VBoxManage list hdds 2>/dev/null | grep -B1 "$base_vdi" | grep "^UUID:" | awk '{print $2}'); do
        VBoxManage closemedium disk "$uuid" 2>/dev/null || true
    done
    
    log "Prerequisites OK"
}

# Create the VM
create_vm() {
    local arch
    arch=$(detect_arch)
    
    local base_vdi="${VM_DIR}/${CACHE_DIR#./}/debian-13-${arch}.vdi"
    local vm_output_dir="${VM_DIR}/${OUTPUT_DIR#./}/${VM_NAME}"
    local vm_vdi="${vm_output_dir}/${VM_NAME}.vdi"
    local cloud_init_iso="${vm_output_dir}/cloud-init.iso"
    
    # Check if VM already exists
    if VBoxManage showvminfo "$VM_NAME" &>/dev/null; then
        log_error "VM '$VM_NAME' already exists"
        log_error "Use: VBoxManage unregistervm '$VM_NAME' --delete"
        exit 1
    fi
    
    # Create VM output directory
    log "Creating VM directory: $vm_output_dir"
    mkdir -p "$vm_output_dir"
    
    # Clone the base VDI
    log "Cloning base VDI..."
    VBoxManage clonemedium disk "$base_vdi" "$vm_vdi"
    log "Cloned VDI: $vm_vdi"
    
    # Resize disk if VM_DISK_SIZE_MB is set (can only grow, not shrink)
    if [[ -n "${VM_DISK_SIZE_MB:-}" && "$VM_DISK_SIZE_MB" -gt 0 ]]; then
        log "Resizing disk to ${VM_DISK_SIZE_MB}MB..."
        VBoxManage modifymedium disk "$vm_vdi" --resize "$VM_DISK_SIZE_MB" 2>/dev/null || \
            log "Note: Disk resize skipped (target may be smaller than source)"
    fi
    
    # Generate cloud-init ISO with static IP
    log "Generating cloud-init ISO..."
    "${SCRIPT_DIR}/generate-cloud-init.sh" \
        --hostname "$VM_NAME" \
        --ip "$VM_IP" \
        --output "$cloud_init_iso"
    
    # Create VM
    log "Creating VM: $VM_NAME"
    
    # Determine OS type based on architecture
    local ostype="Debian_64"
    if [[ "$arch" == "arm64" ]]; then
        ostype="Debian_arm64"
    fi
    
    VBoxManage createvm --name "$VM_NAME" --ostype "$ostype" --register --basefolder "${VM_DIR}/${OUTPUT_DIR#./}"
    
    # Configure VM resources (EFI required for Debian cloud images)
    log "Configuring VM resources..."
    VBoxManage modifyvm "$VM_NAME" \
        --cpus "$VM_CPUS" \
        --memory "$VM_MEMORY_MB" \
        --vram 16 \
        --graphicscontroller vmsvga \
        --firmware efi \
        --boot1 disk \
        --boot2 dvd \
        --boot3 none \
        --boot4 none
    
    # Configure network:
    # - NIC1: NAT with port forwarding (for SSH from host)
    # - NIC2: Internal Network (for VM-to-VM communication)
    log "Configuring NAT (host SSH) + Internal Network (VM-to-VM)..."
    VBoxManage modifyvm "$VM_NAME" \
        --nic1 nat \
        --natpf1 "ssh,tcp,,${SSH_PORT},,22" \
        --nic2 intnet \
        --intnet2 "$VM_INTERNAL_NET"
    
    # Add SATA storage controller
    log "Adding storage controller..."
    VBoxManage storagectl "$VM_NAME" \
        --name "SATA" \
        --add sata \
        --controller IntelAhci \
        --portcount 2
    
    # Attach VDI (boot disk)
    log "Attaching boot disk..."
    VBoxManage storageattach "$VM_NAME" \
        --storagectl "SATA" \
        --port 0 \
        --device 0 \
        --type hdd \
        --medium "$vm_vdi"
    
    # Attach cloud-init ISO
    log "Attaching cloud-init ISO..."
    VBoxManage storageattach "$VM_NAME" \
        --storagectl "SATA" \
        --port 1 \
        --device 0 \
        --type dvddrive \
        --medium "$cloud_init_iso"
    
    # Start VM (GUI mode if VM_GUI=true, otherwise headless)
    if [[ "${VM_GUI:-false}" == "true" ]]; then
        log "Starting VM in GUI mode..."
        VBoxManage startvm "$VM_NAME" --type gui
    else
        log "Starting VM in headless mode..."
        VBoxManage startvm "$VM_NAME" --type headless
    fi
    
    log ""
    log "=========================================="
    log "VM created and started successfully!"
    log "=========================================="
    log ""
    log "VM Details:"
    log "  Name:     $VM_NAME"
    log "  SSH Port: $SSH_PORT (localhost:$SSH_PORT -> VM:22)"
    log "  CPUs:     $VM_CPUS"
    log "  Memory:   ${VM_MEMORY_MB}MB"
    log ""
    log "SSH Access (after cloud-init completes):"
    log "  ssh -p $SSH_PORT student@localhost"
    log "  Password: student"
    log ""
    log "Note: Cloud-init may take 2-3 minutes to complete."
}

# Main
check_prerequisites
create_vm
