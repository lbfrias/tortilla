#!/usr/bin/env bash
# Tortilla - The ultimate learning shell
# Usage: ./run.sh [command]

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Dry-run mode
DRY_RUN=false

# Verbose/Debug mode - enable via DEBUG env var or --verbose flag
VERBOSE="${DEBUG:-0}"

# Debug output function - only prints when verbose mode is enabled
debug() {
    if [[ "$VERBOSE" == "1" ]]; then
        echo -e "${CYAN}[DEBUG]${NC} $*" >&2
    fi
}

# Debug environment variables
debug_env() {
    local name="$1"
    local value="${!name}"
    if [[ "$VERBOSE" == "1" ]]; then
        if [[ -n "$value" ]]; then
            echo -e "${CYAN}[DEBUG]${NC} ENV: $name=$value" >&2
        else
            echo -e "${CYAN}[DEBUG]${NC} ENV: $name=(not set)" >&2
        fi
    fi
}

# Debug docker compose command
debug_docker_compose() {
    if [[ "$VERBOSE" == "1" ]]; then
        echo -e "${CYAN}[DEBUG]${NC} Running: docker compose $*" >&2
    fi
}

# Execute or print command based on dry-run mode
run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "${CYAN}[DRY-RUN]${NC} $*"
    else
        debug "Executing: $*"
        "$@"
    fi
}

# Progress/status messages with timestamps
info() {
    echo -e "${CYAN}[$(date +%H:%M:%S)]${NC} $1"
}

success() {
    echo -e "${GREEN}[$(date +%H:%M:%S)] ✅ $1${NC}"
}

warn() {
    echo -e "${YELLOW}[$(date +%H:%M:%S)] $1${NC}"
}

print_header() {
    echo -e "${CYAN}Tortilla - The ultimate learning shell${NC}"
    echo ""
}

# ============================================================================
# Pre-flight Checks
# ============================================================================

# Check if a port is in use
check_port() {
    local port=$1
    if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
        return 0  # Port is in use
    fi
    return 1  # Port is free
}

# Check prerequisites for running Tortilla
# Args: $1 = "vm" if checking for VM commands
check_prerequisites() {
    local check_vm="${1:-}"
    local errors=0
    
    # Check Docker availability
    if ! command -v docker &> /dev/null; then
        echo -e "${RED}Error: Docker is not installed${NC}"
        echo "  Install Docker: https://docs.docker.com/get-docker/"
        errors=$((errors + 1))
    elif ! docker info &> /dev/null; then
        echo -e "${RED}Error: Docker daemon is not running${NC}"
        echo "  Start Docker Desktop or run: sudo systemctl start docker"
        errors=$((errors + 1))
    fi
    
    # Check Docker Compose availability
    if ! docker compose version &> /dev/null; then
        echo -e "${RED}Error: Docker Compose is not available${NC}"
        echo "  Install Docker Compose: https://docs.docker.com/compose/install/"
        errors=$((errors + 1))
    fi
    
    # Check VirtualBox for VM commands
    if [[ "$check_vm" == "vm" ]]; then
        if ! command -v VBoxManage &> /dev/null; then
            echo -e "${RED}Error: VirtualBox is not installed${NC}"
            echo "  Install VirtualBox: https://www.virtualbox.org/wiki/Downloads"
            errors=$((errors + 1))
        fi
    fi
    
    # Check required ports
    local ports_in_use=()
    local required_ports=(3000 8080 4822 5432)
    
    for port in "${required_ports[@]}"; do
        if check_port $port; then
            ports_in_use+=($port)
        fi
    done
    
    if [[ ${#ports_in_use[@]} -gt 0 ]]; then
        echo -e "${RED}Error: Required ports are already in use: ${ports_in_use[*]}${NC}"
        echo "  Port 3000: Frontend (web UI)"
        echo "  Port 8080: Guacamole server"
        echo "  Port 4822: Guacamole daemon"
        echo "  Port 5432: PostgreSQL database"
        echo ""
        echo "  Stop the conflicting services or use different ports."
        errors=$((errors + 1))
    fi
    
    if [[ $errors -gt 0 ]]; then
        echo ""
        exit 1
    fi
}

print_help() {
    print_header
    echo "Container Target (default):"
    echo "  ./run.sh up          Start Tortilla with container SSH target"
    echo "  ./run.sh down        Stop all services"
    echo "  ./run.sh logs        Follow service logs"
    echo "  ./run.sh clean       Stop services and remove volumes"
    echo ""
    echo "VM Target:"
    echo "  ./run.sh vm-up       Create VMs and start Tortilla with VM targets"
    echo "  ./run.sh vm-down     Stop Tortilla (keeps VMs running)"
    echo "  ./run.sh vm-clean    Stop services, remove volumes, and destroy VMs"
    echo "  ./run.sh vm-status   Show VM status"
    echo ""
    echo "VM Management:"
    echo "  ./run.sh vm-create   Create VMs only (no Tortilla)"
    echo "  ./run.sh vm-ssh N    SSH into VM N (e.g., ./run.sh vm-ssh 2)"
    echo ""
    echo "Development:"
    echo "  ./run.sh dev         Start in development mode (hot reload)"
    echo "  ./run.sh test        Run frontend tests"
    echo "  ./run.sh rebuild     Rebuild frontend container"
    echo ""
    echo "Branded Deployments:"
    echo "  ./run.sh up --brand <name>       Start with custom branding"
    echo "  ./run.sh down --brand <name>     Stop branded deployment"
    echo "  ./run.sh logs --brand <name>     View logs for branded deployment"
    echo "  ./run.sh clean --brand <name>    Clean branded deployment"
    echo "  ./run.sh dev --brand <name>      Dev mode with custom branding"
    echo "  ./run.sh rebuild --brand <name>  Rebuild branded frontend"
    echo "  ./run.sh vm-up --brand <name>    Create VMs with custom branding"
    echo "  ./run.sh vm-down --brand <name>  Stop branded VM deployment"
    echo "  ./run.sh vm-clean --brand <name> Clean branded VM deployment"
    echo "  ./run.sh brand-list              List available brands"
    echo ""
    echo "Options:"
    echo "  --dry-run            Preview commands without executing them"
    echo "  --verbose            Enable verbose output for troubleshooting"
    echo "  DEBUG=1 ./run.sh     Alternative: set DEBUG environment variable"
    echo ""
    echo "  Brands are located in branding/<name>/ with docker-compose.yml"
}

# ============================================================================
# Branding Support
# ============================================================================

BRAND=""

# Parse --brand, --dry-run, and --verbose flags from arguments
# Usage: parse_args "$@" returns remaining args
parse_args() {
    BRAND=""
    DRY_RUN=false
    local args=()
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --brand)
                if [[ -z "$2" || "$2" == -* ]]; then
                    echo -e "${RED}Error: --brand requires a name argument${NC}"
                    exit 1
                fi
                BRAND="$2"
                shift 2
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --verbose)
                VERBOSE="1"
                shift
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done
    # Return remaining args via global
    REMAINING_ARGS=("${args[@]}")
    
    # Debug: show parsed arguments
    if [[ "$VERBOSE" == "1" ]]; then
        debug "Verbose mode enabled"
        debug "Working directory: $(pwd)"
        [[ -n "$BRAND" ]] && debug "Brand: $BRAND"
        [[ "$DRY_RUN" == true ]] && debug "Dry-run mode enabled"
        debug "Command: ${args[*]:-help}"
    fi
}

# Validate brand exists (call this before get_compose_args in commands)
validate_brand() {
    if [[ -n "$BRAND" ]]; then
        local brand_dir="branding/${BRAND}"
        local compose_file="${brand_dir}/docker-compose.yml"
        
        debug "Validating brand: $BRAND"
        debug "Looking for compose file: $compose_file"
        
        if [[ ! -f "$compose_file" ]]; then
            echo -e "${RED}Error: Brand '$BRAND' not found (missing ${compose_file})${NC}"
            exit 1
        fi
        debug "Brand validated successfully"
    fi
}

# Get docker compose arguments for branding
# Returns compose file and env file args if brand is set
get_compose_args() {
    if [[ -n "$BRAND" ]]; then
        local brand_dir="branding/${BRAND}"
        local compose_file="${brand_dir}/docker-compose.yml"
        local env_file="${brand_dir}/config.env"
        
        debug "Building compose args for brand: $BRAND"
        debug "Compose file: $compose_file"
        debug "Env file: $env_file"
        
        # Warn if config.env is missing
        if [[ ! -f "$env_file" ]]; then
            echo -e "${YELLOW}Warning: config.env not found for brand '$BRAND'${NC}" >&2
            debug "Using compose file only (no env file)"
            echo "-f ${compose_file}"
        else
            debug "Using both env file and compose file"
            echo "--env-file ${env_file} -f ${compose_file}"
        fi
    else
        debug "No brand specified, using default docker-compose.yml"
    fi
}

# Get docker compose arguments for VM mode with optional branding
# Returns compose file and env file args for VM mode
# Uses branding/<name>/docker-compose.vm.yml if it exists, otherwise falls back to base
get_vm_compose_args() {
    debug "Building VM compose args"
    if [[ -n "$BRAND" ]]; then
        local brand_dir="branding/${BRAND}"
        local env_file="${brand_dir}/config.env"
        local vm_compose_file="${brand_dir}/docker-compose.vm.yml"
        
        debug "Brand: $BRAND"
        debug "VM compose file: $vm_compose_file"
        debug "Env file: $env_file"
        
        # Use branded VM compose if it exists (has logo mounts, etc.)
        if [[ -f "$vm_compose_file" ]]; then
            debug "Using branded VM compose file"
            if [[ -f "$env_file" ]]; then
                echo "--env-file ${env_file} -f ${vm_compose_file}"
            else
                echo "-f ${vm_compose_file}"
            fi
        else
            # Fallback: use base VM compose with env file (no custom assets)
            debug "Branded VM compose not found, using base VM config"
            echo -e "${YELLOW}Warning: No docker-compose.vm.yml for brand '$BRAND', using base VM config${NC}" >&2
            if [[ -f "$env_file" ]]; then
                echo "--env-file ${env_file} -f docker-compose.vm.yml"
            else
                echo "-f docker-compose.vm.yml"
            fi
        fi
    else
        debug "No brand specified, using base docker-compose.vm.yml"
        echo "-f docker-compose.vm.yml"
    fi
}

# Load branding config for VM provisioning
# Sets WELCOME_MESSAGE and LOGO_FILE from brand's config.env
load_vm_brand_config() {
    if [[ -n "$BRAND" ]]; then
        local brand_dir="branding/${BRAND}"
        local env_file="${brand_dir}/config.env"
        local logo_file="${brand_dir}/logo.txt"
        
        debug "Loading VM brand config for: $BRAND"
        
        if [[ -f "$env_file" ]]; then
            echo -e "${CYAN}Loading branding from $env_file...${NC}"
            debug "Sourcing env file: $env_file"
            # Source the config.env to get WELCOME_MESSAGE
            set -a  # auto-export variables
            source "$env_file"
            set +a
            
            debug_env "WELCOME_MESSAGE"
            debug_env "VITE_APP_NAME"
            debug_env "VITE_PRIMARY_COLOR"
            
            # Set LOGO_FILE if logo.txt exists in brand directory
            if [[ -f "$logo_file" ]]; then
                export LOGO_FILE="$logo_file"
                echo -e "${CYAN}Using logo from $logo_file${NC}"
                debug "Logo file set: $LOGO_FILE"
            fi
        else
            debug "No env file found: $env_file"
        fi
    fi
}

# List available brands
cmd_brand_list() {
    echo -e "${CYAN}Available brands:${NC}"
    echo ""
    
    local found=0
    local max_name_len=0
    local brands=()
    local descriptions=()
    
    # First pass: collect brands and find max name length
    while IFS= read -r compose_file; do
        if [[ -n "$compose_file" ]]; then
            local brand_dir=$(dirname "$compose_file")
            # Get relative path from branding/ directory
            local brand_name="${brand_dir#branding/}"
            local description=""
            
            # Try to extract description from config.env (APP_NAME or first comment)
            local env_file="${brand_dir}/config.env"
            if [[ -f "$env_file" ]]; then
                # Try APP_NAME first
                description=$(grep -E "^APP_NAME=" "$env_file" 2>/dev/null | head -1 | sed 's/^APP_NAME=//' | tr -d '"'"'" | xargs)
                # Fallback to first non-empty comment
                if [[ -z "$description" ]]; then
                    description=$(grep -E "^#[^#]" "$env_file" 2>/dev/null | head -1 | sed 's/^#\s*//' | xargs)
                fi
            fi
            
            brands+=("$brand_name")
            descriptions+=("$description")
            
            local name_len=${#brand_name}
            (( name_len > max_name_len )) && max_name_len=$name_len
            
            found=1
        fi
    done < <(find branding -mindepth 2 -name docker-compose.yml 2>/dev/null | sort)
    
    # Second pass: print with aligned columns
    for i in "${!brands[@]}"; do
        local brand="${brands[$i]}"
        local desc="${descriptions[$i]}"
        printf "  %-${max_name_len}s   %s\n" "$brand" "$desc"
    done
    
    if [[ $found -eq 0 ]]; then
        echo "  (no brands found)"
        echo ""
        echo "  Create a brand by adding:"
        echo "    branding/<name>/docker-compose.yml"
        echo "    branding/<name>/config.env (optional)"
    fi
    echo ""
}

# ============================================================================
# Container Target Commands
# ============================================================================

cmd_up() {
    check_prerequisites
    validate_brand
    local compose_args=$(get_compose_args)
    if [[ -n "$BRAND" ]]; then
        info "Starting Tortilla with brand '$BRAND'..."
    else
        info "Starting Tortilla..."
    fi
    info "Pulling images and building containers..."
    run_cmd docker compose $compose_args up -d
    if [[ "$DRY_RUN" != true ]]; then
        info "Waiting for services to be ready..."
        sleep 2
        success "Tortilla is ready at http://localhost:3000"
    fi
}

cmd_down() {
    validate_brand
    local compose_args=$(get_compose_args)
    if [[ -n "$BRAND" ]]; then
        warn "Stopping Tortilla (brand: $BRAND)..."
    else
        warn "Stopping Tortilla..."
    fi
    run_cmd docker compose $compose_args down
    if [[ "$DRY_RUN" != true ]]; then
        success "Services stopped"
    fi
}

cmd_logs() {
    validate_brand
    local compose_args=$(get_compose_args)
    debug_docker_compose $compose_args logs -f
    run_cmd docker compose $compose_args logs -f
}

cmd_clean() {
    validate_brand
    local compose_args=$(get_compose_args)
    if [[ -n "$BRAND" ]]; then
        warn "Stopping services and removing volumes (brand: $BRAND)..."
    else
        warn "Stopping services and removing volumes..."
    fi
    info "Stopping containers..."
    run_cmd docker compose $compose_args down -v
    if [[ "$DRY_RUN" != true ]]; then
        success "Clean complete"
    fi
}

# ============================================================================
# VM Target Commands
# ============================================================================

cmd_vm_create() {
    check_prerequisites "vm"
    info "Creating VMs..."
    if ! ls targets/vm/cache/*.vdi 1> /dev/null 2>&1; then
        info "Downloading Debian cloud image (first time only)..."
        run_cmd targets/vm/scripts/download-image.sh
    fi
    info "Provisioning virtual machines..."
    run_cmd targets/vm/scripts/create-vms.sh
    if [[ "$DRY_RUN" != true ]]; then
        success "VMs created"
    fi
}

cmd_vm_up() {
    check_prerequisites "vm"
    validate_brand
    
    # Load brand config for VM provisioning (sets WELCOME_MESSAGE, LOGO_FILE)
    load_vm_brand_config
    
    cmd_vm_create
    
    local vm_compose_args=$(get_vm_compose_args)
    
    if [[ -n "$BRAND" ]]; then
        info "Starting Tortilla with VM targets (brand: $BRAND)..."
    else
        info "Starting Tortilla with VM targets..."
    fi
    info "Pulling images and building containers..."
    run_cmd docker compose $vm_compose_args up -d
    
    info "Registering VMs with Guacamole..."
    run_cmd targets/vm/scripts/register-guacamole-connections.sh "$vm_compose_args"
    
    info "Restarting Guacamole to pick up new connections..."
    run_cmd docker compose $vm_compose_args restart guacamole
    
    if [[ "$DRY_RUN" != true ]]; then
        info "Waiting for services to be ready..."
        sleep 3
        
        source targets/vm/config.sh
        debug_env "VM_COUNT"
        debug_env "VM_NAME_PREFIX"
        success "Tortilla is ready at http://localhost:3000"
        echo "   VMs available: ${VM_COUNT} nodes"
    fi
}

cmd_vm_down() {
    validate_brand
    local vm_compose_args=$(get_vm_compose_args)
    if [[ -n "$BRAND" ]]; then
        warn "Stopping Tortilla (brand: $BRAND, VMs kept running)..."
    else
        warn "Stopping Tortilla (VMs kept running)..."
    fi
    run_cmd docker compose $vm_compose_args down
    if [[ "$DRY_RUN" != true ]]; then
        success "Services stopped (VMs still running)"
    fi
}

cmd_vm_clean() {
    validate_brand
    local vm_compose_args=$(get_vm_compose_args)
    if [[ -n "$BRAND" ]]; then
        warn "Stopping VM services and removing volumes (brand: $BRAND)..."
    else
        warn "Stopping VM services and removing volumes..."
    fi
    info "Stopping containers..."
    run_cmd docker compose $vm_compose_args down -v
    warn "Destroying VMs..."
    run_cmd targets/vm/scripts/teardown.sh
    if [[ "$DRY_RUN" != true ]]; then
        success "VM clean complete"
    fi
}

cmd_vm_status() {
    echo "VM Status:"
    source targets/vm/config.sh
    for i in $(seq 1 $VM_COUNT); do
        run_cmd VBoxManage showvminfo "${VM_NAME_PREFIX}-${i}" --machinereadable 2>/dev/null | grep -E "^(name|VMState)=" || echo "${VM_NAME_PREFIX}-${i}: not found"
    done
}

cmd_vm_ssh() {
    local n=$1
    
    # Load VM config to get VM_COUNT
    source targets/vm/config.sh
    
    # Check if N is provided
    if [ -z "$n" ]; then
        echo -e "${RED}Error: VM number is required${NC}"
        echo -e "Usage: ./run.sh vm-ssh N  (where N is 1-${VM_COUNT})"
        exit 1
    fi
    
    # Check if N is a valid positive integer
    if ! [[ "$n" =~ ^[1-9][0-9]*$ ]]; then
        echo -e "${RED}Error: '$n' is not a valid VM number${NC}"
        echo -e "Usage: ./run.sh vm-ssh N  (where N is 1-${VM_COUNT})"
        exit 1
    fi
    
    # Check if N is within range
    if [ "$n" -lt 1 ] || [ "$n" -gt "$VM_COUNT" ]; then
        echo -e "${RED}Error: VM number $n is out of range${NC}"
        echo -e "Valid range: 1-${VM_COUNT}"
        exit 1
    fi
    
    local ssh_port=$((VM_SSH_PORT_START + n - 1))
    echo "Connecting to ${VM_NAME_PREFIX}-${n} via localhost:${ssh_port}..."
    run_cmd ssh -p "$ssh_port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@localhost"
}

# ============================================================================
# Development Commands
# ============================================================================

cmd_dev() {
    check_prerequisites
    validate_brand
    local compose_args=$(get_compose_args)
    if [[ -n "$BRAND" ]]; then
        info "Starting development server with brand '$BRAND'..."
    else
        info "Starting development server..."
    fi
    info "Building and starting containers..."
    run_cmd docker compose $compose_args up -d
    if [[ "$DRY_RUN" != true ]]; then
        success "Development server running at http://localhost:3000"
    fi
}

cmd_test() {
    check_prerequisites
    info "Running frontend tests..."
    run_cmd docker compose -f docker-compose.test.yml run --rm frontend npm run test:run
    if [[ "$DRY_RUN" != true ]]; then
        success "Tests complete"
    fi
}

cmd_rebuild() {
    check_prerequisites
    validate_brand
    local compose_args=$(get_compose_args)
    if [[ -n "$BRAND" ]]; then
        info "Rebuilding frontend container (brand: $BRAND)..."
    else
        info "Rebuilding frontend container..."
    fi
    info "Building image..."
    run_cmd docker compose $compose_args up -d --build frontend
    if [[ "$DRY_RUN" != true ]]; then
        success "Frontend rebuilt"
    fi
}

# ============================================================================
# Main
# ============================================================================

# Parse all arguments
parse_args "$@"
set -- "${REMAINING_ARGS[@]}"

case "${1:-help}" in
    up)         cmd_up ;;
    down)       cmd_down ;;
    logs)       cmd_logs ;;
    clean)      cmd_clean ;;
    vm-up)      cmd_vm_up ;;
    vm-down)    cmd_vm_down ;;
    vm-create)  cmd_vm_create ;;
    vm-clean)   cmd_vm_clean ;;
    vm-status)  cmd_vm_status ;;
    vm-ssh)     cmd_vm_ssh "$2" ;;
    dev)        cmd_dev ;;
    test)       cmd_test ;;
    rebuild)    cmd_rebuild ;;
    brand-list) cmd_brand_list ;;
    help|--help|-h)
        print_help
        ;;
    *)
        echo -e "${RED}Unknown command: $1${NC}"
        echo ""
        print_help
        exit 1
        ;;
esac
