#!/usr/bin/env bash
#
# Register VM SSH connections with Guacamole
# Usage: register-guacamole-connections.sh
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${VM_DIR}/../.." && pwd)"

source "${VM_DIR}/config.sh"

echo "Registering VMs with Guacamole..."
echo ""

cd "$REPO_ROOT"

# Remove default test-server connection (not used with VMs)
docker compose -f docker-compose.vm.yml exec -T postgres psql -U guacamole_user -d guacamole_db -q -c \
    "DELETE FROM guacamole_connection WHERE connection_name = 'test-server';" 2>/dev/null || true

# Only register VMs that actually exist
registered_count=0
for ((i=1; i<=VM_COUNT; i++)); do
    name="${VM_NAME_PREFIX}-${i}"
    
    # Check if VM exists in VirtualBox
    if ! VBoxManage showvminfo "$name" &>/dev/null; then
        continue
    fi
    
    ssh_port=$((VM_SSH_PORT_START + i - 1))
    conn_name="Tortilla Node ${i}"
    registered_count=$((registered_count + 1))
    
    echo "  - $conn_name (host.docker.internal:$ssh_port)"
    
    # Delete existing connection if it exists, then insert fresh
    docker compose -f docker-compose.vm.yml exec -T postgres psql -U guacamole_user -d guacamole_db -q << EOSQL
-- Delete existing connection (cascade deletes parameters and permissions)
DELETE FROM guacamole_connection WHERE connection_name = '$conn_name';

-- Insert new connection
INSERT INTO guacamole_connection (connection_name, protocol) VALUES ('$conn_name', 'ssh');

-- Get the connection_id
DO \$\$
DECLARE
    conn_id INTEGER;
    entity_id INTEGER;
BEGIN
    SELECT connection_id INTO conn_id FROM guacamole_connection WHERE connection_name = '$conn_name';
    
    -- Insert parameters
    INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
    VALUES 
        (conn_id, 'hostname', 'host.docker.internal'),
        (conn_id, 'port', '$ssh_port'),
        (conn_id, 'username', '$SSH_USER'),
        (conn_id, 'password', '$SSH_PASSWORD');
    
    -- Grant permission to guacadmin
    SELECT guacamole_entity.entity_id INTO entity_id 
    FROM guacamole_entity 
    WHERE name = 'guacadmin' AND type = 'USER';
    
    IF entity_id IS NOT NULL THEN
        INSERT INTO guacamole_connection_permission (entity_id, connection_id, permission)
        VALUES (entity_id, conn_id, 'READ')
        ON CONFLICT DO NOTHING;
    END IF;
END \$\$;
EOSQL

done

if [ "$registered_count" -eq 0 ]; then
    echo "⚠️  No VMs found to register. Run vm-create first."
    exit 1
fi

echo ""
echo "✅ $registered_count VM(s) registered with Guacamole!"
echo ""
echo "Available connections:"
docker compose -f docker-compose.vm.yml exec -T postgres psql -U guacamole_user -d guacamole_db -t -c \
    "SELECT connection_name FROM guacamole_connection;"
