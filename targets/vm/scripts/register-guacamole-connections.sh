#!/usr/bin/env bash
#
# Register VM SSH connections with Guacamole
# Usage: register-guacamole-connections.sh [compose-args]
# Example: register-guacamole-connections.sh "--env-file branding/sample/config.env -f branding/sample/docker-compose.vm.yml"
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${VM_DIR}/../.." && pwd)"

source "${VM_DIR}/config.sh"
source "${SCRIPT_DIR}/common.sh"

# Accept compose args as parameter, default to base VM compose
# Store as array for proper handling
COMPOSE_ARGS="${1:--f docker-compose.vm.yml}"

# Parse compose args into array
read -ra COMPOSE_ARGS_ARRAY <<< "$COMPOSE_ARGS"

echo "Registering VMs with Guacamole..."
echo ""

cd "$REPO_ROOT"

# Remove default test-server connection (not used with VMs)
docker compose "${COMPOSE_ARGS_ARRAY[@]}" exec -T postgres psql -U guacamole_user -d guacamole_db -q -c \
    "DELETE FROM guacamole_connection WHERE connection_name = 'test-server';" 2>/dev/null || true

# Only register VMs that actually exist (uses vm_exists from common.sh)
registered_count=0
for ((i=1; i<=VM_COUNT; i++)); do
    name=$(get_vm_name "$i")
    
    # Check if VM exists in VirtualBox
    if ! vm_exists "$name"; then
        continue
    fi
    
    ssh_port=$(get_ssh_port "$i")
    conn_name="Tortilla Node ${i}"
    registered_count=$((registered_count + 1))
    
    echo "  - $conn_name (host.docker.internal:$ssh_port)"
    
    # Build SQL and execute via file to avoid heredoc issues
    sql_file=$(mktemp)
    cat > "$sql_file" << EOSQL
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
    
    -- Grant permission to student
    SELECT guacamole_entity.entity_id INTO entity_id 
    FROM guacamole_entity 
    WHERE name = 'student' AND type = 'USER';
    
    IF entity_id IS NOT NULL THEN
        INSERT INTO guacamole_connection_permission (entity_id, connection_id, permission)
        VALUES (entity_id, conn_id, 'READ')
        ON CONFLICT DO NOTHING;
    END IF;
END \$\$;
EOSQL
    
    # Execute the SQL file
    cat "$sql_file" | docker compose "${COMPOSE_ARGS_ARRAY[@]}" exec -T postgres psql -U guacamole_user -d guacamole_db -q
    rm -f "$sql_file"

done

if [ "$registered_count" -eq 0 ]; then
    echo "⚠️  No VMs found to register. Run vm-create first."
    exit 1
fi

echo ""
echo "✅ $registered_count VM(s) registered with Guacamole!"
echo ""
echo "Available connections:"
docker compose "${COMPOSE_ARGS_ARRAY[@]}" exec -T postgres psql -U guacamole_user -d guacamole_db -t -c \
    "SELECT connection_name FROM guacamole_connection;"
