# Unregister VM connections from Guacamole
# Usage: .\unregister-guacamole-connections.ps1

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
$RepoRoot = Split-Path -Parent (Split-Path -Parent $VMDir)

. "$VMDir\config.ps1"
. "$ScriptDir\common.ps1"

Write-Log "Unregistering VMs from Guacamole..."
Write-Host ""

Set-Location $RepoRoot

# List existing connections
Write-Host "Current Tortilla Node connections:"
$connections = docker compose -f docker-compose.yml exec -T postgres `
    psql -U guacamole_user -d guacamole_db --quiet -t -c `
    "SELECT connection_name FROM guacamole_connection WHERE connection_name LIKE 'Tortilla Node %';" 2>$null

if ($connections) {
    foreach ($conn in $connections -split "`n") {
        $conn = $conn.Trim()
        if ($conn) {
            Write-Host "  - $conn"
        }
    }
} else {
    Write-Host "  (none found)"
}

# Delete connections
Write-Log "Deleting Tortilla Node connections..."

$sql = @"
-- Remove all Tortilla lab VM connections
DELETE FROM guacamole_connection WHERE connection_name LIKE 'Tortilla Node %';
"@

$sql | docker compose -f docker-compose.yml exec -T postgres psql -U guacamole_user -d guacamole_db --quiet

if ($LASTEXITCODE -eq 0) {
    Write-Host "✅ Connections removed successfully" -ForegroundColor Green
} else {
    Write-Host "⚠️  Some connections may not have been removed" -ForegroundColor Yellow
}
