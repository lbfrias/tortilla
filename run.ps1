# Tortilla - The ultimate learning shell
# Usage: .\run.ps1 [command]

param(
    [Parameter(Position=0)]
    [string]$Command = "help",
    
    [Parameter(Position=1)]
    [string]$Arg1
)

$ErrorActionPreference = "Stop"

# ============================================================================
# Helper Functions
# ============================================================================

function Write-Header {
    Write-Host "Tortilla - The ultimate learning shell" -ForegroundColor Cyan
    Write-Host ""
}

function Write-Help {
    Write-Header
    Write-Host "Container Target (default):"
    Write-Host "  .\run.ps1 up          Start Tortilla with container SSH target"
    Write-Host "  .\run.ps1 down        Stop all services"
    Write-Host "  .\run.ps1 logs        Follow service logs"
    Write-Host "  .\run.ps1 clean       Stop services and remove volumes"
    Write-Host ""
    Write-Host "VM Target:"
    Write-Host "  .\run.ps1 vm-up       Create VMs and start Tortilla with VM targets"
    Write-Host "  .\run.ps1 vm-down     Stop Tortilla (keeps VMs running)"
    Write-Host "  .\run.ps1 vm-clean    Stop services, remove volumes, and destroy VMs"
    Write-Host "  .\run.ps1 vm-status   Show VM status"
    Write-Host ""
    Write-Host "VM Management:"
    Write-Host "  .\run.ps1 vm-create   Create VMs only (no Tortilla)"
    Write-Host "  .\run.ps1 vm-ssh N    SSH into VM N (e.g., .\run.ps1 vm-ssh 2)"
    Write-Host ""
    Write-Host "Development:"
    Write-Host "  .\run.ps1 dev         Start in development mode (hot reload)"
    Write-Host "  .\run.ps1 test        Run frontend tests"
    Write-Host "  .\run.ps1 rebuild     Rebuild frontend container"
}

function Get-VMConfig {
    # Load VM config from PowerShell config file
    $configPath = "targets\vm\config.ps1"
    if (Test-Path $configPath) {
        . $configPath
    } else {
        # Fallback defaults
        $script:VM_COUNT = 3
        $script:VM_NAME_PREFIX = "tortilla-node"
        $script:VM_SSH_PORT_START = 2210
        $script:SSH_USER = "student"
    }
}

# ============================================================================
# Container Target Commands
# ============================================================================

function Invoke-Up {
    Write-Host "Starting Tortilla..." -ForegroundColor Green
    docker compose up -d
    Write-Host "✅ Tortilla is ready at http://localhost:3000" -ForegroundColor Green
}

function Invoke-Down {
    Write-Host "Stopping Tortilla..." -ForegroundColor Yellow
    docker compose down
}

function Invoke-Logs {
    docker compose logs -f
}

function Invoke-Clean {
    Write-Host "Stopping services and removing volumes..." -ForegroundColor Yellow
    docker compose down -v
    Write-Host "✅ Clean complete" -ForegroundColor Green
}

# ============================================================================
# VM Target Commands
# ============================================================================

function Invoke-VMCreate {
    Write-Host "Creating VMs..." -ForegroundColor Green
    
    $vdiFiles = Get-ChildItem -Path "targets\vm\cache\*.vdi" -ErrorAction SilentlyContinue
    if (-not $vdiFiles) {
        Write-Host "Downloading Debian image (first time only)..."
        & "targets\vm\scripts\download-image.ps1"
    }
    
    & "targets\vm\scripts\create-vms.ps1"
}

function Invoke-VMUp {
    Invoke-VMCreate
    
    Write-Host "Starting Tortilla with VM targets..." -ForegroundColor Green
    docker compose -f docker-compose.vm.yml up -d
    
    Write-Host ""
    Write-Host "Registering VMs with Guacamole..."
    & "targets\vm\scripts\register-guacamole-connections.ps1"
    
    Write-Host ""
    Write-Host "Restarting Guacamole to pick up new connections..."
    docker compose -f docker-compose.vm.yml restart guacamole
    
    Write-Host ""
    Get-VMConfig
    Write-Host "✅ Tortilla is ready at http://localhost:3000" -ForegroundColor Green
    Write-Host "   VMs available: $VM_COUNT nodes"
}

function Invoke-VMDown {
    Write-Host "Stopping Tortilla (VMs kept running)..." -ForegroundColor Yellow
    docker compose -f docker-compose.vm.yml down
}

function Invoke-VMClean {
    Write-Host "Stopping VM services and removing volumes..." -ForegroundColor Yellow
    docker compose -f docker-compose.vm.yml down -v
    Write-Host "Destroying VMs..." -ForegroundColor Red
    & "targets\vm\scripts\teardown.ps1"
    Write-Host "✅ VM clean complete" -ForegroundColor Green
}

function Invoke-VMStatus {
    Write-Host "VM Status:"
    Get-VMConfig
    
    for ($i = 1; $i -le $VM_COUNT; $i++) {
        $vmName = "$VM_NAME_PREFIX-$i"
        try {
            $output = & VBoxManage showvminfo $vmName --machinereadable 2>&1
            if ($LASTEXITCODE -eq 0) {
                $output | Select-String -Pattern "^(name|VMState)=" | ForEach-Object { $_.Line }
            } else {
                Write-Host "${vmName}: not found"
            }
        } catch {
            Write-Host "${vmName}: not found"
        }
    }
}

function Invoke-VMSSH {
    param([string]$N)
    
    if (-not $N) {
        Write-Host "Usage: .\run.ps1 vm-ssh N  (where N is the VM number)" -ForegroundColor Red
        exit 1
    }
    
    Get-VMConfig
    $vmNum = [int]$N
    $sshPort = $VM_SSH_PORT_START + $vmNum - 1
    
    Write-Host "Connecting to $VM_NAME_PREFIX-$N via localhost:$sshPort..."
    ssh -p $sshPort -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL "${SSH_USER}@localhost"
}

# ============================================================================
# Development Commands
# ============================================================================

function Invoke-Dev {
    docker compose up -d
    Write-Host "Development server running at http://localhost:3000" -ForegroundColor Green
}

function Invoke-Test {
    docker compose -f docker-compose.test.yml run --rm frontend npm run test:run
}

function Invoke-Rebuild {
    Write-Host "Rebuilding frontend container..." -ForegroundColor Green
    docker compose up -d --build frontend
}

# ============================================================================
# Main
# ============================================================================

switch ($Command.ToLower()) {
    "up"         { Invoke-Up }
    "down"       { Invoke-Down }
    "logs"       { Invoke-Logs }
    "clean"      { Invoke-Clean }
    "vm-up"      { Invoke-VMUp }
    "vm-down"    { Invoke-VMDown }
    "vm-create"  { Invoke-VMCreate }
    "vm-clean"   { Invoke-VMClean }
    "vm-status"  { Invoke-VMStatus }
    "vm-ssh"     { Invoke-VMSSH -N $Arg1 }
    "dev"        { Invoke-Dev }
    "test"       { Invoke-Test }
    "rebuild"    { Invoke-Rebuild }
    "help"       { Write-Help }
    "--help"     { Write-Help }
    "-h"         { Write-Help }
    default {
        Write-Host "Unknown command: $Command" -ForegroundColor Red
        Write-Host ""
        Write-Help
        exit 1
    }
}
