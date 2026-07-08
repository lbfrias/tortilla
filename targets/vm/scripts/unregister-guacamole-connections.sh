#!/usr/bin/env bash
#
# Remove VM SSH connections from Guacamole
# Usage: unregister-guacamole-connections.sh
#
# This script removes all Tortilla lab VM connections from Guacamole.
# Run this before destroying VMs or to clean up stale connections.
#
set -euo pipefail

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${VM_DIR}/../.." && pwd)"

# Logging
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

# Main function
main() {
    log "Removing Tortilla VM connections from Guacamole..."
    
    # Check if postgres container is running
    if ! docker compose -f "${REPO_ROOT}/docker-compose.yml" ps postgres 2>/dev/null | grep -q "running"; then
        log_error "PostgreSQL container is not running. Start services with: docker compose up -d"
        exit 1
    fi
    
    # List existing connections before deletion
    log "Current Tortilla Node connections:"
    docker compose -f "${REPO_ROOT}/docker-compose.yml" exec -T postgres \
        psql -U guacamole_user -d guacamole_db --quiet -t -c \
        "SELECT connection_name FROM guacamole_connection WHERE connection_name LIKE 'Tortilla Node %';" \
        2>/dev/null | grep -v "^$" | while read -r name; do
            echo "  - ${name}"
        done || echo "  (none found)"
    
    # Delete connections (CASCADE will remove parameters and permissions)
    log "Deleting Tortilla Node connections..."
    
    docker compose -f "${REPO_ROOT}/docker-compose.yml" exec -T postgres \
        psql -U guacamole_user -d guacamole_db --quiet <<EOF
-- Remove all Tortilla lab VM connections
-- Note: Foreign key constraints with ON DELETE CASCADE will automatically
-- remove associated parameters and permissions
DELETE FROM guacamole_connection WHERE connection_name LIKE 'Tortilla Node %';
EOF
    
    if [[ $? -eq 0 ]]; then
        log "Successfully removed Tortilla VM connections from Guacamole"
    else
        log_error "Failed to remove connections"
        exit 1
    fi
}

# Run main
main "$@"
