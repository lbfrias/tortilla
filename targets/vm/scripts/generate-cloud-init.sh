#!/bin/bash
#
# Generate cloud-init ISO for VM provisioning
# Usage: ./generate-cloud-init.sh --hostname <name> --output <path> [--ip <address>]
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="${SCRIPT_DIR}/../cloud-init"
source "${SCRIPT_DIR}/../config.sh"

# Default values
HOSTNAME=""
IP_ADDRESS=""
OUTPUT_PATH=""

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --hostname)
            HOSTNAME="$2"
            shift 2
            ;;
        --ip)
            IP_ADDRESS="$2"
            shift 2
            ;;
        --output)
            OUTPUT_PATH="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 --hostname <name> --output <path> [--ip <address>]"
            echo ""
            echo "Options:"
            echo "  --hostname    VM hostname (e.g., tortilla-node-1)"
            echo "  --output      Output path for the cloud-init ISO"
            echo "  --ip          (Optional) Static IP for host-only network"
            echo ""
            echo "Example:"
            echo "  $0 --hostname tortilla-node-1 --output ./output/node1/cloud-init.iso"
            exit 0
            ;;
        *)
            echo "Error: Unknown option $1"
            exit 1
            ;;
    esac
done

# Validate required arguments
if [[ -z "$HOSTNAME" ]]; then
    echo "Error: --hostname is required"
    exit 1
fi

if [[ -z "$OUTPUT_PATH" ]]; then
    echo "Error: --output is required"
    exit 1
fi

# Create temporary directory for cloud-init files
WORK_DIR=$(mktemp -d)
trap "rm -rf '$WORK_DIR'" EXIT

echo "Generating cloud-init configuration for ${HOSTNAME}..."

# Generate password hash for SSH user
PASSWORD_HASH=$(openssl passwd -6 -salt "$(openssl rand -base64 8)" "${SSH_PASSWORD}")

# Generate instance ID (unique per VM)
INSTANCE_ID="${HOSTNAME}-$(date +%Y%m%d%H%M%S)"

# Get SSH public key from host (first available)
SSH_PUBLIC_KEY=""
for key_file in ~/.ssh/id_rsa.pub ~/.ssh/id_ed25519.pub ~/.ssh/id_ecdsa.pub; do
    if [[ -f "$key_file" ]]; then
        SSH_PUBLIC_KEY=$(cat "$key_file")
        break
    fi
done

# Generate logo base64 from file or use default
if [[ -n "${LOGO_FILE:-}" && -f "${LOGO_FILE}" ]]; then
    LOGO_BASE64=$(base64 < "${LOGO_FILE}" | tr -d '\n')
else
    LOGO_BASE64="${DEFAULT_LOGO_BASE64}"
fi

# Process user-data template
sed -e "s|{{HOSTNAME}}|${HOSTNAME}|g" \
    -e "s|{{PASSWORD_HASH}}|${PASSWORD_HASH}|g" \
    -e "s|{{IP_ADDRESS}}|${IP_ADDRESS}|g" \
    -e "s|{{SSH_PUBLIC_KEY}}|${SSH_PUBLIC_KEY}|g" \
    -e "s|{{LOGO_BASE64}}|${LOGO_BASE64}|g" \
    -e "s|{{WELCOME_MESSAGE}}|${WELCOME_MESSAGE}|g" \
    -e "s|{{SSH_USER}}|${SSH_USER}|g" \
    -e "s|{{SSH_PASSWORD}}|${SSH_PASSWORD}|g" \
    "${TEMPLATE_DIR}/user-data.template" > "${WORK_DIR}/user-data"

# Process meta-data template
sed -e "s|{{INSTANCE_ID}}|${INSTANCE_ID}|g" \
    -e "s|{{HOSTNAME}}|${HOSTNAME}|g" \
    "${TEMPLATE_DIR}/meta-data.template" > "${WORK_DIR}/meta-data"

# Process network-config - skip for Debian (uses system defaults with DHCP)
# Debian cloud images have issues with cloud-init network-config on VirtualBox
# The NAT interface will get DHCP automatically from VirtualBox
touch "${WORK_DIR}/network-config"  # Empty file to satisfy ISO creation

# Ensure output directory exists
mkdir -p "$(dirname "$OUTPUT_PATH")"

# Generate ISO (cross-platform)
echo "Creating cloud-init ISO at ${OUTPUT_PATH}..."

if [[ "$(uname)" == "Darwin" ]]; then
    # macOS: use hdiutil
    hdiutil makehybrid -iso -joliet -default-volume-name cidata \
        -o "${OUTPUT_PATH%.iso}" "$WORK_DIR"
    # hdiutil adds .iso extension automatically if not present
    if [[ ! -f "$OUTPUT_PATH" && -f "${OUTPUT_PATH%.iso}.iso" ]]; then
        mv "${OUTPUT_PATH%.iso}.iso" "$OUTPUT_PATH"
    fi
elif command -v genisoimage &> /dev/null; then
    # Linux with genisoimage
    genisoimage -output "$OUTPUT_PATH" -volid cidata -joliet -rock \
        "${WORK_DIR}/user-data" "${WORK_DIR}/meta-data" "${WORK_DIR}/network-config"
elif command -v mkisofs &> /dev/null; then
    # Linux with mkisofs
    mkisofs -output "$OUTPUT_PATH" -volid cidata -joliet -rock \
        "${WORK_DIR}/user-data" "${WORK_DIR}/meta-data" "${WORK_DIR}/network-config"
else
    echo "Error: No ISO creation tool found. Install genisoimage or mkisofs."
    exit 1
fi

echo "Cloud-init ISO created successfully: ${OUTPUT_PATH}"
echo ""
echo "Configuration:"
echo "  Hostname:    ${HOSTNAME}"
if [[ -n "$IP_ADDRESS" ]]; then
    echo "  IP Address:  ${IP_ADDRESS}"
else
    echo "  IP Address:  DHCP"
fi
echo "  Instance ID: ${INSTANCE_ID}"
echo "  User:        ${SSH_USER} (password: ${SSH_PASSWORD})"
