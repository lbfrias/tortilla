# VM Target Configuration for Tortilla (PowerShell)

# VM Topology (configurable via environment variables)
$script:VM_COUNT = if ($env:VM_COUNT) { [int]$env:VM_COUNT } else { 3 }

# Parallel VM creation (default: false for safety - resource intensive)
# Set to "true" to create VMs concurrently for faster setup with 5+ VMs
$script:PARALLEL_VM_CREATION = if ($env:PARALLEL_VM_CREATION -eq "true") { $true } else { $false }

# VM Resources
$script:VM_CPUS = if ($env:VM_CPUS) { [int]$env:VM_CPUS } else { 2 }
$script:VM_MEMORY_MB = if ($env:VM_MEMORY_MB) { [int]$env:VM_MEMORY_MB } else { 2048 }
$script:VM_DISK_SIZE_MB = if ($env:VM_DISK_SIZE_MB) { [int]$env:VM_DISK_SIZE_MB } else { 10240 }

# VM Naming
$script:VM_ARCH = if ([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -eq "Arm64") { "arm64" } else { "amd64" }
$script:VM_NAME_PREFIX = if ($env:VM_NAME_PREFIX) { $env:VM_NAME_PREFIX } else { "tortilla-$VM_ARCH-node" }

# Networking
$script:VM_SSH_PORT_START = if ($env:VM_SSH_PORT_START) { [int]$env:VM_SSH_PORT_START } else { 2210 }
$script:VM_INTERNAL_NET = if ($env:VM_INTERNAL_NET) { $env:VM_INTERNAL_NET } else { "tortilla-internal" }
$script:VM_INTERNAL_IP_PREFIX = if ($env:VM_INTERNAL_IP_PREFIX) { $env:VM_INTERNAL_IP_PREFIX } else { "192.168.100" }

# Image URLs (Debian 13 Trixie cloud images)
$script:IMAGE_URL_AMD64 = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.raw"
$script:IMAGE_URL_ARM64 = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-arm64.raw"

# Directories (outside repo for portability)
# Uses ~/.tortilla/vm/ by default so repo can be copied without large VM files
$script:TORTILLA_HOME = if ($env:TORTILLA_HOME) { $env:TORTILLA_HOME } else { Join-Path $HOME ".tortilla" }
$script:CACHE_DIR = if ($env:CACHE_DIR) { $env:CACHE_DIR } else { Join-Path $TORTILLA_HOME "vm\cache" }
$script:OUTPUT_DIR = if ($env:OUTPUT_DIR) { $env:OUTPUT_DIR } else { Join-Path $TORTILLA_HOME "vm\output" }

# SSH credentials (configurable via env vars)
$script:SSH_USER = if ($env:SSH_USER) { $env:SSH_USER } else { "student" }
$script:SSH_PASSWORD = if ($env:SSH_PASSWORD) { $env:SSH_PASSWORD } else { "student" }

# SSH Wait Timeouts
$script:SSH_TIMEOUT_SECONDS = if ($env:SSH_TIMEOUT_SECONDS) { [int]$env:SSH_TIMEOUT_SECONDS } else { 300 }
$script:SSH_RETRY_INTERVAL = if ($env:SSH_RETRY_INTERVAL) { [int]$env:SSH_RETRY_INTERVAL } else { 5 }

# Branding
$script:WELCOME_MESSAGE = if ($env:WELCOME_MESSAGE) { $env:WELCOME_MESSAGE } else { "Welcome to Tortilla - The Ultimate Learning Shell" }
$script:DEFAULT_LOGO_BASE64 = "ICAgICAgICAgICAgICAgICAgICAgJSUlQAogICAgICAgICAgICUlIyMlJSUlJSUjKisrKiMjJSUlCiAgICAgICAgJSUjKiMqLTo6Ojo6Ojo6Oj0qIysrPT0jJQogICAgICAlKj0qKjo6Ojo6Ojo6Ojo6OjotLTorJSMlPSslJQogICAgICUlKyM6OiMrOjo6Ojo6Ojo6Ojo6LS0tLSUlIys9KyUKICAgJSUrKis6Ojo6OiotOjo6Ojo6Ojo6Oi0tLS06IysrKz0lJSUKICBAIz0qIzo6LS06Ojo6Ojo6Ojo6Ojo6Oi0tLS0tPSUlJSsjPSolCiAgQCMrIzo6Ojo6Ojo6Ojo6Ojo6Ojo6Ojo6LS0tLS09JSojKiUrIyUKICAgJSsjOjo6Ojo6Ojo6Ojo6Ojo6Ojo6Oi0tLS0tLS0qIyUqKyotJQogICAlKyM6Ojo6Ojo6Ojo6Ojo6Ojo6Ojo6LS0tLS0tLTojKj0jKy0jCiAgICAlJSstLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0jKyMrPSUKICAgICAgQCUjKioqKioqKioqKioqKioqKioqKioqKioqKislJSMlCg=="
