#!/usr/bin/env bash
# VM Target Configuration for Tortilla

# VM Topology (configurable)
VM_COUNT=${VM_COUNT:-3}

# Parallel VM creation (default: false for safety - resource intensive)
# Set to "true" to create VMs concurrently for faster setup with 5+ VMs
PARALLEL_VM_CREATION=${PARALLEL_VM_CREATION:-false}

# VM Resources
VM_CPUS=${VM_CPUS:-2}
VM_MEMORY_MB=${VM_MEMORY_MB:-2048}
VM_DISK_SIZE_MB=${VM_DISK_SIZE_MB:-10240}  # 10GB default for K8s labs

# VM Naming
VM_ARCH=$(uname -m | sed 's/x86_64/amd64/; s/aarch64/arm64/')
VM_NAME_PREFIX=${VM_NAME_PREFIX:-"tortilla-${VM_ARCH}-node"}

# Networking
# - NAT with port forwarding for host SSH access (localhost:2210, 2211, 2212...)
# - Internal Network for VM-to-VM communication (192.168.100.x)
VM_SSH_PORT_START=${VM_SSH_PORT_START:-2210}
VM_INTERNAL_NET=${VM_INTERNAL_NET:-"tortilla-internal"}
VM_INTERNAL_IP_PREFIX=${VM_INTERNAL_IP_PREFIX:-"192.168.100"}

# Image URLs (Debian 13 Trixie cloud images - raw format, cloud-init ready)
IMAGE_URL_AMD64="https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.raw"
IMAGE_URL_ARM64="https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-arm64.raw"

# Directories (outside repo for portability)
# Uses ~/.tortilla/vm/ by default so repo can be copied without large VM files
TORTILLA_HOME="${TORTILLA_HOME:-${HOME}/.tortilla}"
CACHE_DIR="${CACHE_DIR:-${TORTILLA_HOME}/vm/cache}"
OUTPUT_DIR="${OUTPUT_DIR:-${TORTILLA_HOME}/vm/output}"

# SSH credentials for student user (configurable via env vars)
SSH_USER="${SSH_USER:-student}"
SSH_PASSWORD="${SSH_PASSWORD:-student}"

# SSH Wait Timeouts
SSH_TIMEOUT_SECONDS=${SSH_TIMEOUT_SECONDS:-300}      # Max wait time for SSH (5 minutes)
SSH_RETRY_INTERVAL=${SSH_RETRY_INTERVAL:-5}          # Seconds between retry attempts

# Branding (override in your fork)
WELCOME_MESSAGE="${WELCOME_MESSAGE:-Welcome to Tortilla - The Ultimate Learning Shell}"
# Logo file path (plain ASCII art text file)
LOGO_FILE="${LOGO_FILE:-}"
# Default logo as base64 (used if LOGO_FILE not set)
DEFAULT_LOGO_BASE64="ICAgICAgICAgICAgICAgICAgICAgJSUlQAogICAgICAgICAgICUlIyMlJSUlJSUjKisrKiMjJSUlCiAgICAgICAgJSUjKiMqLTo6Ojo6Ojo6Oj0qIysrPT0jJQogICAgICAlKj0qKjo6Ojo6Ojo6Ojo6OjotLTorJSMlPSslJQogICAgICUlKyM6OiMrOjo6Ojo6Ojo6Ojo6LS0tLSUlIys9KyUKICAgJSUrKis6Ojo6OiotOjo6Ojo6Ojo6Oi0tLS06IysrKz0lJSUKICBAIz0qIzo6LS06Ojo6Ojo6Ojo6Ojo6Oi0tLS0tPSUlJSsjPSolCiAgQCMrIzo6Ojo6Ojo6Ojo6Ojo6Ojo6Ojo6LS0tLS09JSojKiUrIyUKICAgJSsjOjo6Ojo6Ojo6Ojo6Ojo6Ojo6Oi0tLS0tLS0qIyUqKyotJQogICAlKyM6Ojo6Ojo6Ojo6Ojo6Ojo6Ojo6LS0tLS0tLTojKj0jKy0jCiAgICAlJSstLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0jKyMrPSUKICAgICAgQCUjKioqKioqKioqKioqKioqKioqKioqKioqKislJSMlCg=="
