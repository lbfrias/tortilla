# Register VM SSH connections with Guacamole
# Usage: .\register-guacamole-connections.ps1 [-ComposeArgs @('-f', 'docker-compose.vm.yml')]

param(
    [string[]]$ComposeArgs = @('-f', 'docker-compose.vm.yml')
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
$RepoRoot = Split-Path -Parent (Split-Path -Parent $VMDir)

. "$VMDir\config.ps1"
. "$ScriptDir\common.ps1"

Write-Host "Registering VMs with Guacamole..."
Write-Host ""

Set-Location $RepoRoot

# Remove default test-server connection
docker compose @ComposeArgs exec -T postgres psql -U guacamole_user -d guacamole_db -q -c `
    "DELETE FROM guacamole_connection WHERE connection_name = 'test-server';" 2>$null

$registeredCount = 0

# Register VMs using helper functions from common.ps1
for ($i = 1; $i -le $VM_COUNT; $i++) {
    $name = Get-VMName -Index $i
    
    # Check if VM exists (uses Test-VMExists from common.ps1)
    if (-not (Test-VMExists -Name $name)) {
        continue
    }
    
    $sshPort = Get-SSHPort -Index $i
    $connName = "Tortilla Node $i"
    $registeredCount++
    
    Write-Host "  - $connName (host.docker.internal:$sshPort)"
    
    # SQL to register connection
    $sql = @"
-- Delete existing connection
DELETE FROM guacamole_connection WHERE connection_name = '$connName';

-- Insert new connection
INSERT INTO guacamole_connection (connection_name, protocol) VALUES ('$connName', 'ssh');

-- Add parameters and permissions
DO `$`$
DECLARE
    conn_id INTEGER;
    entity_id INTEGER;
BEGIN
    SELECT connection_id INTO conn_id FROM guacamole_connection WHERE connection_name = '$connName';
    
    INSERT INTO guacamole_connection_parameter (connection_id, parameter_name, parameter_value)
    VALUES 
        (conn_id, 'hostname', 'host.docker.internal'),
        (conn_id, 'port', '$sshPort'),
        (conn_id, 'username', '$SSH_USER'),
        (conn_id, 'password', '$SSH_PASSWORD');
    
    SELECT guacamole_entity.entity_id INTO entity_id 
    FROM guacamole_entity 
    WHERE name = 'student' AND type = 'USER';
    
    IF entity_id IS NOT NULL THEN
        INSERT INTO guacamole_connection_permission (entity_id, connection_id, permission)
        VALUES (entity_id, conn_id, 'READ')
        ON CONFLICT DO NOTHING;
    END IF;
END `$`$;
"@
    
    $sql | docker compose @ComposeArgs exec -T postgres psql -U guacamole_user -d guacamole_db -q
}

if ($registeredCount -eq 0) {
    Write-Host "Warning: No VMs found to register. Run vm-create first." -ForegroundColor Yellow
    exit 1
}

Write-Host ""
Write-Host "✅ $registeredCount VM(s) registered with Guacamole!" -ForegroundColor Green
Write-Host ""
Write-Host "Available connections:"
docker compose @ComposeArgs exec -T postgres psql -U guacamole_user -d guacamole_db -t -c `
    "SELECT connection_name FROM guacamole_connection;"
