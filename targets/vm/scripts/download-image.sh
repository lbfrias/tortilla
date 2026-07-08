#!/usr/bin/env bash
# Download and prepare Debian cloud image for VirtualBox VMs
set -euo pipefail

# Get script directory and source config
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${VM_DIR}/config.sh"

# Logging with timestamps
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

# Detect host architecture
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

# Main download function
download_image() {
    local arch
    arch=$(detect_arch)
    log "Detected host architecture: ${arch}"
    
    # Set image URL based on architecture
    local image_url
    if [[ "${arch}" == "amd64" ]]; then
        image_url="${IMAGE_URL_AMD64}"
    else
        image_url="${IMAGE_URL_ARM64}"
    fi
    
    # Define file paths (CACHE_DIR is absolute from config.sh)
    local cache_dir="${CACHE_DIR}"
    local vdi_file="${cache_dir}/debian-13-${arch}.vdi"
    local raw_file="${cache_dir}/debian-13-${arch}.raw"
    
    # Ensure cache directory exists
    mkdir -p "${cache_dir}"
    
    # Check if VDI already exists
    if [[ -f "${vdi_file}" ]]; then
        log "VDI image already exists: ${vdi_file}"
        log "Skipping download. Delete the file to re-download."
        return 0
    fi
    
    # Check if raw image is cached (skip download)
    if [[ -f "${raw_file}" ]]; then
        log "Using cached image: ${raw_file}"
    else
        # Download the image with retry on slow connection
        log "Downloading Debian 13 cloud image (${arch})..."
        log "URL: ${image_url}"
        
        local max_retries=3
        local retry=0
        local success=false
        
        while [[ $retry -lt $max_retries ]] && [[ "$success" == "false" ]]; do
            retry=$((retry + 1))
            log "Download attempt ${retry}/${max_retries}..."
            
            # Use -C - to resume partial downloads, --speed-limit and --speed-time to retry on slow connections
            if curl -L -C - --progress-bar \
                    --speed-limit 100000 --speed-time 30 \
                    --retry 3 --retry-delay 5 \
                    -o "${raw_file}" "${image_url}"; then
                success=true
                log "Download complete: ${raw_file}"
            else
                log "Download attempt ${retry} failed or too slow, retrying..."
                sleep 5
            fi
        done
        
        if [[ "$success" == "false" ]]; then
            log_error "Failed to download image after ${max_retries} attempts"
            rm -f "${raw_file}"
            exit 1
        fi
    fi
    
    # Convert raw image to VDI format
    log "Converting raw image to VDI format..."
    if ! VBoxManage convertfromraw "${raw_file}" "${vdi_file}" --format VDI; then
        log_error "Failed to convert image to VDI"
        rm -f "${vdi_file}"
        exit 1
    fi
    log "Conversion complete: ${vdi_file}"
    
    # Keep raw cached for faster rebuilds
    log "Keeping raw image cached: ${raw_file}"
    
    # Resize VDI to configured disk size
    log "Resizing VDI to ${VM_DISK_SIZE_MB} MB..."
    if ! VBoxManage modifymedium disk "${vdi_file}" --resize "${VM_DISK_SIZE_MB}" 2>/dev/null; then
        log "Note: VDI resize skipped (not supported on this VirtualBox version)"
        log "The VM disk will use the original size and can be expanded later"
    else
        log "Resize complete"
    fi
    
    log "Debian 13 cloud image (${arch}) ready: ${vdi_file}"
}

# Run main function
download_image
