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

print_header() {
    echo -e "${CYAN}Tortilla - The ultimate learning shell${NC}"
    echo ""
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
}

# ============================================================================
# Container Target Commands
# ============================================================================

cmd_up() {
    echo -e "${GREEN}Starting Tortilla...${NC}"
    docker compose up -d
    echo -e "${GREEN}✅ Tortilla is ready at http://localhost:3000${NC}"
}

cmd_down() {
    echo -e "${YELLOW}Stopping Tortilla...${NC}"
    docker compose down
}

cmd_logs() {
    docker compose logs -f
}

cmd_clean() {
    echo -e "${YELLOW}Stopping services and removing volumes...${NC}"
    docker compose down -v
    echo -e "${GREEN}✅ Clean complete${NC}"
}

# ============================================================================
# VM Target Commands
# ============================================================================

cmd_vm_create() {
    echo -e "${GREEN}Creating VMs...${NC}"
    if [ ! -f targets/vm/cache/*.vdi ]; then
        echo "Downloading Ubuntu image (first time only)..."
        targets/vm/scripts/download-image.sh
    fi
    targets/vm/scripts/create-vms.sh
}

cmd_vm_up() {
    cmd_vm_create
    
    echo -e "${GREEN}Starting Tortilla with VM targets...${NC}"
    docker compose -f docker-compose.vm.yml up -d
    
    echo ""
    echo "Registering VMs with Guacamole..."
    targets/vm/scripts/register-guacamole-connections.sh
    
    echo ""
    echo "Restarting Guacamole to pick up new connections..."
    docker compose -f docker-compose.vm.yml restart guacamole
    
    echo ""
    source targets/vm/config.sh
    echo -e "${GREEN}✅ Tortilla is ready at http://localhost:3000${NC}"
    echo "   VMs available: ${VM_COUNT} nodes"
}

cmd_vm_down() {
    echo -e "${YELLOW}Stopping Tortilla (VMs kept running)...${NC}"
    docker compose -f docker-compose.vm.yml down
}

cmd_vm_clean() {
    echo -e "${YELLOW}Stopping VM services and removing volumes...${NC}"
    docker compose -f docker-compose.vm.yml down -v
    echo -e "${RED}Destroying VMs...${NC}"
    targets/vm/scripts/teardown.sh
    echo -e "${GREEN}✅ VM clean complete${NC}"
}

cmd_vm_status() {
    echo "VM Status:"
    source targets/vm/config.sh
    for i in $(seq 1 $VM_COUNT); do
        VBoxManage showvminfo "${VM_NAME_PREFIX}-${i}" --machinereadable 2>/dev/null | grep -E "^(name|VMState)=" || echo "${VM_NAME_PREFIX}-${i}: not found"
    done
}

cmd_vm_ssh() {
    local n=$1
    if [ -z "$n" ]; then
        echo -e "${RED}Usage: ./run.sh vm-ssh N  (where N is the VM number)${NC}"
        exit 1
    fi
    
    source targets/vm/config.sh
    local ssh_port=$((VM_SSH_PORT_START + n - 1))
    echo "Connecting to ${VM_NAME_PREFIX}-${n} via localhost:${ssh_port}..."
    ssh -p "$ssh_port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@localhost"
}

# ============================================================================
# Development Commands
# ============================================================================

cmd_dev() {
    docker compose up -d
    echo -e "${GREEN}Development server running at http://localhost:3000${NC}"
}

cmd_test() {
    docker compose -f docker-compose.test.yml run --rm frontend npm run test:run
}

cmd_rebuild() {
    echo -e "${GREEN}Rebuilding frontend container...${NC}"
    docker compose up -d --build frontend
}

# ============================================================================
# Main
# ============================================================================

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
