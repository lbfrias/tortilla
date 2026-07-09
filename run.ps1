# Tortilla - The ultimate learning shell
# Usage: .\run.ps1 [command] [-Brand <name>] [-DryRun] [-Verbose]

[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [string]$Command = "help",
    
    [Parameter(Position=1)]
    [string]$Arg1,
    
    [Parameter()]
    [string]$Brand,
    
    [Parameter()]
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

# ============================================================================
# Helper Functions
# ============================================================================

# Debug output functions - only print when -Verbose is used
function Write-Debug-Info {
    param([string]$Message)
    Write-Verbose "[DEBUG] $Message"
}

function Write-Debug-Env {
    param([string]$Name)
    $value = [Environment]::GetEnvironmentVariable($Name)
    if ($value) {
        Write-Verbose "[DEBUG] ENV: $Name=$value"
    } else {
        Write-Verbose "[DEBUG] ENV: $Name=(not set)"
    }
}

function Write-Debug-DockerCompose {
    param([string[]]$Args)
    Write-Verbose "[DEBUG] Running: docker compose $($Args -join ' ')"
}

# Execute or print command based on DryRun mode
function Invoke-RunCommand {
    param(
        [Parameter(Mandatory=$true)]
        [scriptblock]$ScriptBlock,
        
        [Parameter()]
        [string]$DisplayCommand
    )
    
    if ($DryRun) {
        Write-Host "[DRY-RUN] $DisplayCommand" -ForegroundColor Cyan
    } else {
        Write-Debug-Info "Executing: $DisplayCommand"
        & $ScriptBlock
    }
}

function Write-Status {
    param(
        [string]$Message,
        [string]$Type = "Info"
    )
    
    $timestamp = Get-Date -Format "HH:mm:ss"
    
    switch ($Type) {
        "Info"    { Write-Host "[$timestamp] $Message" -ForegroundColor Cyan }
        "Success" { Write-Host "[$timestamp] ✅ $Message" -ForegroundColor Green }
        "Warning" { Write-Host "[$timestamp] $Message" -ForegroundColor Yellow }
        "Error"   { Write-Host "[$timestamp] $Message" -ForegroundColor Red }
        default   { Write-Host "[$timestamp] $Message" }
    }
}

function Write-Header {
    Write-Host "Tortilla - The ultimate learning shell" -ForegroundColor Cyan
    Write-Host ""
}

# ============================================================================
# Pre-flight Checks
# ============================================================================

function Test-PortInUse {
    param([int]$Port)
    
    $connection = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    return $null -ne $connection
}

function Test-Prerequisites {
    param([switch]$CheckVM)
    
    $errors = 0
    
    # Check Docker availability
    $dockerCmd = Get-Command docker -ErrorAction SilentlyContinue
    if (-not $dockerCmd) {
        Write-Host "Error: Docker is not installed" -ForegroundColor Red
        Write-Host "  Install Docker: https://docs.docker.com/get-docker/"
        $errors++
    } else {
        $dockerInfo = docker info 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "Error: Docker daemon is not running" -ForegroundColor Red
            Write-Host "  Start Docker Desktop or the Docker service"
            $errors++
        }
    }
    
    # Check Docker Compose availability
    $composeVersion = docker compose version 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error: Docker Compose is not available" -ForegroundColor Red
        Write-Host "  Install Docker Compose: https://docs.docker.com/compose/install/"
        $errors++
    }
    
    # Check VirtualBox for VM commands
    if ($CheckVM) {
        $vboxCmd = Get-Command VBoxManage -ErrorAction SilentlyContinue
        if (-not $vboxCmd) {
            Write-Host "Error: VirtualBox is not installed" -ForegroundColor Red
            Write-Host "  Install VirtualBox: https://www.virtualbox.org/wiki/Downloads"
            $errors++
        }
    }
    
    # Check required ports
    $requiredPorts = @(3000, 8080, 4822, 5432)
    $portsInUse = @()
    
    foreach ($port in $requiredPorts) {
        if (Test-PortInUse -Port $port) {
            $portsInUse += $port
        }
    }
    
    if ($portsInUse.Count -gt 0) {
        Write-Host "Error: Required ports are already in use: $($portsInUse -join ', ')" -ForegroundColor Red
        Write-Host "  Port 3000: Frontend (web UI)"
        Write-Host "  Port 8080: Guacamole server"
        Write-Host "  Port 4822: Guacamole daemon"
        Write-Host "  Port 5432: PostgreSQL database"
        Write-Host ""
        Write-Host "  Stop the conflicting services or use different ports."
        $errors++
    }
    
    if ($errors -gt 0) {
        Write-Host ""
        exit 1
    }
}

function Get-ComposeArgs {
    param([string]$BrandName)
    
    if (-not $BrandName) {
        Write-Debug-Info "No brand specified, using default docker-compose.yml"
        return @()
    }
    
    $brandPath = "branding\$BrandName"
    $composePath = "$brandPath\docker-compose.yml"
    $envPath = "$brandPath\config.env"
    
    Write-Debug-Info "Building compose args for brand: $BrandName"
    Write-Debug-Info "Compose file: $composePath"
    Write-Debug-Info "Env file: $envPath"
    
    # Check docker-compose.yml exists (required)
    if (-not (Test-Path $composePath)) {
        Write-Host "Error: Brand '$BrandName' not found or missing docker-compose.yml" -ForegroundColor Red
        Write-Host "Expected: $composePath" -ForegroundColor Red
        Write-Host ""
        Write-Host "Available brands:" -ForegroundColor Yellow
        Invoke-BrandList
        exit 1
    }
    
    Write-Debug-Info "Brand validated successfully"
    
    # Check config.env exists (optional, warn if missing)
    if (-not (Test-Path $envPath)) {
        Write-Host "Warning: config.env not found for brand '$BrandName'" -ForegroundColor Yellow
        Write-Host "Using docker-compose.yml only" -ForegroundColor Yellow
        Write-Debug-Info "Using compose file only (no env file)"
        return @("-f", $composePath)
    }
    
    Write-Debug-Info "Using both env file and compose file"
    return @("--env-file", $envPath, "-f", $composePath)
}

function Invoke-BrandList {
    $brandingRoot = Join-Path (Get-Location) "branding"
    $composeFiles = Get-ChildItem -Path "branding" -Filter "docker-compose.yml" -Recurse -ErrorAction SilentlyContinue
    
    if (-not $composeFiles) {
        Write-Host "  (no brands found)"
        Write-Host ""
        Write-Host "  Create a brand by adding:"
        Write-Host "    branding\<name>\docker-compose.yml"
        Write-Host "    branding\<name>\config.env (optional)"
        return
    }
    
    # Collect brands with their descriptions
    $brandData = @()
    foreach ($compose in $composeFiles) {
        $brandDir = $compose.Directory.FullName
        # Get relative path from branding/ directory
        $brandName = $brandDir.Substring($brandingRoot.Length + 1).Replace("\", "/")
        $description = ""
        
        # Try to extract description from config.env (APP_NAME or first comment)
        $envPath = Join-Path $brandDir "config.env"
        if (Test-Path $envPath) {
            $envContent = Get-Content $envPath -ErrorAction SilentlyContinue
            # Try APP_NAME first
            $appNameLine = $envContent | Where-Object { $_ -match '^\s*APP_NAME=' } | Select-Object -First 1
            if ($appNameLine) {
                $description = ($appNameLine -replace '^\s*APP_NAME=', '').Trim('"', "'", ' ')
            }
            # Fallback to first non-empty comment
            if (-not $description) {
                $commentLine = $envContent | Where-Object { $_ -match '^\s*#[^#]' } | Select-Object -First 1
                if ($commentLine) {
                    $description = ($commentLine -replace '^\s*#\s*', '').Trim()
                }
            }
        }
        
        $brandData += [PSCustomObject]@{
            Name = $brandName
            Description = $description
        }
    }
    
    # Find max name length for alignment
    $maxNameLen = ($brandData | ForEach-Object { $_.Name.Length } | Measure-Object -Maximum).Maximum
    
    # Print with aligned columns
    foreach ($brand in $brandData | Sort-Object Name) {
        $paddedName = $brand.Name.PadRight($maxNameLen)
        Write-Host "  $paddedName   $($brand.Description)"
    }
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
    Write-Host ""
    Write-Host "Branded Deployments:"
    Write-Host "  .\run.ps1 up -Brand <name>       Start with custom branding"
    Write-Host "  .\run.ps1 down -Brand <name>     Stop branded deployment"
    Write-Host "  .\run.ps1 logs -Brand <name>     View logs for branded deployment"
    Write-Host "  .\run.ps1 clean -Brand <name>    Clean branded deployment"
    Write-Host "  .\run.ps1 dev -Brand <name>      Dev mode with custom branding"
    Write-Host "  .\run.ps1 rebuild -Brand <name>  Rebuild branded frontend"
    Write-Host "  .\run.ps1 vm-up -Brand <name>    Create VMs with custom branding"
    Write-Host "  .\run.ps1 vm-down -Brand <name>  Stop branded VM deployment"
    Write-Host "  .\run.ps1 vm-clean -Brand <name> Clean branded VM deployment"
    Write-Host "  .\run.ps1 brand-list             List available brands"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -DryRun              Preview commands without executing them"
    Write-Host "  -Verbose             Enable verbose output for troubleshooting"
    Write-Host "  `$env:DEBUG=1        Alternative: set DEBUG environment variable"
    Write-Host ""
    Write-Host "  Brands are located in branding\<name>\ with docker-compose.yml"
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

function Get-VMComposeArgs {
    param([string]$BrandName)
    
    Write-Debug-Info "Building VM compose args"
    
    if (-not $BrandName) {
        Write-Debug-Info "No brand specified, using base docker-compose.vm.yml"
        return @("-f", "docker-compose.vm.yml")
    }
    
    $brandPath = "branding\$BrandName"
    $envPath = "$brandPath\config.env"
    
    Write-Debug-Info "Brand: $BrandName"
    Write-Debug-Info "Env file: $envPath"
    
    if (Test-Path $envPath) {
        Write-Debug-Info "Using env file with base VM compose"
        return @("--env-file", $envPath, "-f", "docker-compose.vm.yml")
    } else {
        Write-Debug-Info "No env file, using base VM compose only"
        return @("-f", "docker-compose.vm.yml")
    }
}

function Load-VMBrandConfig {
    param([string]$BrandName)
    
    if (-not $BrandName) {
        return
    }
    
    $brandPath = "branding\$BrandName"
    $envPath = "$brandPath\config.env"
    $logoPath = "$brandPath\logo.txt"
    
    Write-Debug-Info "Loading VM brand config for: $BrandName"
    
    if (Test-Path $envPath) {
        Write-Host "Loading branding from $envPath..." -ForegroundColor Cyan
        Write-Debug-Info "Sourcing env file: $envPath"
        
        # Parse config.env and set environment variables
        Get-Content $envPath | ForEach-Object {
            if ($_ -match '^\s*([^#=]+)=(.*)$') {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim().Trim('"').Trim("'")
                [Environment]::SetEnvironmentVariable($key, $value, "Process")
            }
        }
        
        Write-Debug-Env "WELCOME_MESSAGE"
        Write-Debug-Env "VITE_APP_NAME"
        Write-Debug-Env "VITE_PRIMARY_COLOR"
        
        # Set LOGO_FILE if logo.txt exists in brand directory
        if (Test-Path $logoPath) {
            [Environment]::SetEnvironmentVariable("LOGO_FILE", $logoPath, "Process")
            Write-Host "Using logo from $logoPath" -ForegroundColor Cyan
            Write-Debug-Info "Logo file set: $logoPath"
        }
    } else {
        Write-Debug-Info "No env file found: $envPath"
    }
}

# ============================================================================
# Container Target Commands
# ============================================================================

function Invoke-Up {
    param([string[]]$ComposeArgs)
    
    Test-Prerequisites
    Write-Status "Starting Tortilla..."
    Write-Status "Pulling images and building containers..."
    if ($ComposeArgs.Count -gt 0) {
        Write-Debug-DockerCompose (@($ComposeArgs) + @("up", "-d"))
        Invoke-RunCommand -ScriptBlock { docker compose @ComposeArgs up -d } -DisplayCommand "docker compose $($ComposeArgs -join ' ') up -d"
    } else {
        Write-Debug-DockerCompose @("up", "-d")
        Invoke-RunCommand -ScriptBlock { docker compose up -d } -DisplayCommand "docker compose up -d"
    }
    if (-not $DryRun) {
        Write-Status "Waiting for services to be ready..."
        Start-Sleep -Seconds 2
        Write-Status "Tortilla is ready at http://localhost:3000" -Type "Success"
    }
}

function Invoke-Down {
    param([string[]]$ComposeArgs)
    
    Write-Status "Stopping Tortilla..." -Type "Warning"
    if ($ComposeArgs.Count -gt 0) {
        Write-Debug-DockerCompose (@($ComposeArgs) + @("down"))
        Invoke-RunCommand -ScriptBlock { docker compose @ComposeArgs down } -DisplayCommand "docker compose $($ComposeArgs -join ' ') down"
    } else {
        Write-Debug-DockerCompose @("down")
        Invoke-RunCommand -ScriptBlock { docker compose down } -DisplayCommand "docker compose down"
    }
    if (-not $DryRun) {
        Write-Status "Services stopped" -Type "Success"
    }
}

function Invoke-Logs {
    param([string[]]$ComposeArgs)
    
    if ($ComposeArgs.Count -gt 0) {
        Invoke-RunCommand -ScriptBlock { docker compose @ComposeArgs logs -f } -DisplayCommand "docker compose $($ComposeArgs -join ' ') logs -f"
    } else {
        Invoke-RunCommand -ScriptBlock { docker compose logs -f } -DisplayCommand "docker compose logs -f"
    }
}

function Invoke-Clean {
    param([string[]]$ComposeArgs)
    
    Write-Status "Stopping services and removing volumes..." -Type "Warning"
    Write-Status "Stopping containers..."
    if ($ComposeArgs.Count -gt 0) {
        Write-Debug-DockerCompose (@($ComposeArgs) + @("down", "-v"))
        Invoke-RunCommand -ScriptBlock { docker compose @ComposeArgs down -v } -DisplayCommand "docker compose $($ComposeArgs -join ' ') down -v"
    } else {
        Write-Debug-DockerCompose @("down", "-v")
        Invoke-RunCommand -ScriptBlock { docker compose down -v } -DisplayCommand "docker compose down -v"
    }
    if (-not $DryRun) {
        Write-Status "Clean complete" -Type "Success"
    }
}

# ============================================================================
# VM Target Commands
# ============================================================================

function Invoke-VMCreate {
    Test-Prerequisites -CheckVM
    Write-Status "Creating VMs..."
    
    Write-Debug-Info "Checking for cached VDI images in targets\vm\cache\"
    $vdiFiles = Get-ChildItem -Path "targets\vm\cache\*.vdi" -ErrorAction SilentlyContinue
    if (-not $vdiFiles) {
        Write-Status "Downloading Debian image (first time only)..."
        Write-Debug-Info "Running: targets\vm\scripts\download-image.ps1"
        Invoke-RunCommand -ScriptBlock { & "targets\vm\scripts\download-image.ps1" } -DisplayCommand "targets\vm\scripts\download-image.ps1"
    } else {
        Write-Debug-Info "VDI image already cached"
    }
    
    Write-Status "Provisioning virtual machines..."
    Write-Debug-Info "Running: targets\vm\scripts\create-vms.ps1"
    Invoke-RunCommand -ScriptBlock { & "targets\vm\scripts\create-vms.ps1" } -DisplayCommand "targets\vm\scripts\create-vms.ps1"
    if (-not $DryRun) {
        Write-Status "VMs created" -Type "Success"
    }
}

function Invoke-VMUp {
    param([string]$BrandName)
    
    # Validate brand if provided
    if ($BrandName) {
        $brandPath = "branding\$BrandName"
        $composePath = "$brandPath\docker-compose.yml"
        if (-not (Test-Path $composePath)) {
            Write-Host "Error: Brand '$BrandName' not found (missing $composePath)" -ForegroundColor Red
            exit 1
        }
    }
    
    # Load brand config for VM provisioning
    Load-VMBrandConfig -BrandName $BrandName
    
    Invoke-VMCreate
    
    $vmComposeArgs = Get-VMComposeArgs -BrandName $BrandName
    
    if ($BrandName) {
        Write-Status "Starting Tortilla with VM targets (brand: $BrandName)..."
    } else {
        Write-Status "Starting Tortilla with VM targets..."
    }
    Write-Status "Pulling images and building containers..."
    Write-Debug-DockerCompose (@($vmComposeArgs) + @("up", "-d"))
    Invoke-RunCommand -ScriptBlock { docker compose @vmComposeArgs up -d } -DisplayCommand "docker compose $($vmComposeArgs -join ' ') up -d"
    
    Write-Status "Registering VMs with Guacamole..."
    Write-Debug-Info "Running: targets\vm\scripts\register-guacamole-connections.ps1"
    Invoke-RunCommand -ScriptBlock { & "targets\vm\scripts\register-guacamole-connections.ps1" -ComposeArgs $vmComposeArgs } -DisplayCommand "targets\vm\scripts\register-guacamole-connections.ps1 -ComposeArgs $($vmComposeArgs -join ' ')"
    
    Write-Status "Restarting Guacamole to pick up new connections..."
    Write-Debug-DockerCompose (@($vmComposeArgs) + @("restart", "guacamole"))
    Invoke-RunCommand -ScriptBlock { docker compose @vmComposeArgs restart guacamole } -DisplayCommand "docker compose $($vmComposeArgs -join ' ') restart guacamole"
    
    if (-not $DryRun) {
        Write-Status "Waiting for services to be ready..."
        Start-Sleep -Seconds 3
        
        Get-VMConfig
        Write-Debug-Env "VM_COUNT"
        Write-Debug-Env "VM_NAME_PREFIX"
        Write-Status "Tortilla is ready at http://localhost:3000" -Type "Success"
        Write-Host "   VMs available: $VM_COUNT nodes"
    }
}

function Invoke-VMDown {
    param([string]$BrandName)
    
    # Validate brand if provided
    if ($BrandName) {
        $brandPath = "branding\$BrandName"
        $composePath = "$brandPath\docker-compose.yml"
        if (-not (Test-Path $composePath)) {
            Write-Host "Error: Brand '$BrandName' not found (missing $composePath)" -ForegroundColor Red
            exit 1
        }
    }
    
    $vmComposeArgs = Get-VMComposeArgs -BrandName $BrandName
    
    if ($BrandName) {
        Write-Status "Stopping Tortilla (brand: $BrandName, VMs kept running)..." -Type "Warning"
    } else {
        Write-Status "Stopping Tortilla (VMs kept running)..." -Type "Warning"
    }
    Write-Debug-DockerCompose (@($vmComposeArgs) + @("down"))
    Invoke-RunCommand -ScriptBlock { docker compose @vmComposeArgs down } -DisplayCommand "docker compose $($vmComposeArgs -join ' ') down"
    if (-not $DryRun) {
        Write-Status "Services stopped (VMs still running)" -Type "Success"
    }
}

function Invoke-VMClean {
    param([string]$BrandName)
    
    # Validate brand if provided
    if ($BrandName) {
        $brandPath = "branding\$BrandName"
        $composePath = "$brandPath\docker-compose.yml"
        if (-not (Test-Path $composePath)) {
            Write-Host "Error: Brand '$BrandName' not found (missing $composePath)" -ForegroundColor Red
            exit 1
        }
    }
    
    $vmComposeArgs = Get-VMComposeArgs -BrandName $BrandName
    
    if ($BrandName) {
        Write-Status "Stopping VM services and removing volumes (brand: $BrandName)..." -Type "Warning"
    } else {
        Write-Status "Stopping VM services and removing volumes..." -Type "Warning"
    }
    Write-Status "Stopping containers..."
    Write-Debug-DockerCompose (@($vmComposeArgs) + @("down", "-v"))
    Invoke-RunCommand -ScriptBlock { docker compose @vmComposeArgs down -v } -DisplayCommand "docker compose $($vmComposeArgs -join ' ') down -v"
    Write-Status "Destroying VMs..." -Type "Warning"
    Write-Debug-Info "Running: targets\vm\scripts\teardown.ps1"
    Invoke-RunCommand -ScriptBlock { & "targets\vm\scripts\teardown.ps1" } -DisplayCommand "targets\vm\scripts\teardown.ps1"
    if (-not $DryRun) {
        Write-Status "VM clean complete" -Type "Success"
    }
}

function Invoke-VMStatus {
    Write-Host "VM Status:"
    Get-VMConfig
    
    for ($i = 1; $i -le $VM_COUNT; $i++) {
        $vmName = "$VM_NAME_PREFIX-$i"
        try {
            Invoke-RunCommand -ScriptBlock {
                $output = & VBoxManage showvminfo $vmName --machinereadable 2>&1
                if ($LASTEXITCODE -eq 0) {
                    $output | Select-String -Pattern "^(name|VMState)=" | ForEach-Object { $_.Line }
                } else {
                    Write-Host "${vmName}: not found"
                }
            } -DisplayCommand "VBoxManage showvminfo $vmName --machinereadable"
        } catch {
            Write-Host "${vmName}: not found"
        }
    }
}

function Invoke-VMSSH {
    param([string]$N)
    
    # Load VM config to get VM_COUNT
    Get-VMConfig
    
    # Check if N is provided
    if (-not $N) {
        Write-Host "Error: VM number is required" -ForegroundColor Red
        Write-Host "Usage: .\run.ps1 vm-ssh N  (where N is 1-$VM_COUNT)"
        exit 1
    }
    
    # Check if N is a valid positive integer
    $vmNum = 0
    if (-not [int]::TryParse($N, [ref]$vmNum) -or $vmNum -lt 1) {
        Write-Host "Error: '$N' is not a valid VM number" -ForegroundColor Red
        Write-Host "Usage: .\run.ps1 vm-ssh N  (where N is 1-$VM_COUNT)"
        exit 1
    }
    
    # Check if N is within range
    if ($vmNum -lt 1 -or $vmNum -gt $VM_COUNT) {
        Write-Host "Error: VM number $vmNum is out of range" -ForegroundColor Red
        Write-Host "Valid range: 1-$VM_COUNT"
        exit 1
    }
    
    $sshPort = $VM_SSH_PORT_START + $vmNum - 1
    
    Write-Host "Connecting to $VM_NAME_PREFIX-$vmNum via localhost:$sshPort..."
    Invoke-RunCommand -ScriptBlock { ssh -p $sshPort -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL "${SSH_USER}@localhost" } -DisplayCommand "ssh -p $sshPort -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL ${SSH_USER}@localhost"
}

# ============================================================================
# Development Commands
# ============================================================================

function Invoke-Dev {
    param([string[]]$ComposeArgs)
    
    Test-Prerequisites
    Write-Status "Starting development server..."
    Write-Status "Building and starting containers..."
    if ($ComposeArgs.Count -gt 0) {
        Write-Debug-DockerCompose (@($ComposeArgs) + @("up", "-d"))
        Invoke-RunCommand -ScriptBlock { docker compose @ComposeArgs up -d } -DisplayCommand "docker compose $($ComposeArgs -join ' ') up -d"
    } else {
        Write-Debug-DockerCompose @("up", "-d")
        Invoke-RunCommand -ScriptBlock { docker compose up -d } -DisplayCommand "docker compose up -d"
    }
    if (-not $DryRun) {
        Write-Status "Development server running at http://localhost:3000" -Type "Success"
    }
}

function Invoke-Test {
    Test-Prerequisites
    Write-Status "Running frontend tests..."
    Write-Debug-DockerCompose @("-f", "docker-compose.test.yml", "run", "--rm", "frontend", "npm", "run", "test:run")
    Invoke-RunCommand -ScriptBlock { docker compose -f docker-compose.test.yml run --rm frontend npm run test:run } -DisplayCommand "docker compose -f docker-compose.test.yml run --rm frontend npm run test:run"
    if (-not $DryRun) {
        Write-Status "Tests complete" -Type "Success"
    }
}

function Invoke-Rebuild {
    param([string[]]$ComposeArgs)
    
    Test-Prerequisites
    Write-Status "Rebuilding frontend container..."
    Write-Status "Building image..."
    if ($ComposeArgs.Count -gt 0) {
        Write-Debug-DockerCompose (@($ComposeArgs) + @("up", "-d", "--build", "frontend"))
        Invoke-RunCommand -ScriptBlock { docker compose @ComposeArgs up -d --build frontend } -DisplayCommand "docker compose $($ComposeArgs -join ' ') up -d --build frontend"
    } else {
        Write-Debug-DockerCompose @("up", "-d", "--build", "frontend")
        Invoke-RunCommand -ScriptBlock { docker compose up -d --build frontend } -DisplayCommand "docker compose up -d --build frontend"
    }
    if (-not $DryRun) {
        Write-Status "Frontend rebuilt" -Type "Success"
    }
}

# ============================================================================
# Main
# ============================================================================

# Show verbose info if enabled
Write-Debug-Info "Verbose mode enabled"
Write-Debug-Info "Working directory: $(Get-Location)"
if ($Brand) { Write-Debug-Info "Brand: $Brand" }
Write-Debug-Info "Command: $Command"

# Get compose args for branded commands
$composeArgs = Get-ComposeArgs -BrandName $Brand

switch ($Command.ToLower()) {
    "up"         { Invoke-Up -ComposeArgs $composeArgs }
    "down"       { Invoke-Down -ComposeArgs $composeArgs }
    "logs"       { Invoke-Logs -ComposeArgs $composeArgs }
    "clean"      { Invoke-Clean -ComposeArgs $composeArgs }
    "vm-up"      { Invoke-VMUp -BrandName $Brand }
    "vm-down"    { Invoke-VMDown -BrandName $Brand }
    "vm-create"  { Invoke-VMCreate }
    "vm-clean"   { Invoke-VMClean -BrandName $Brand }
    "vm-status"  { Invoke-VMStatus }
    "vm-ssh"     { Invoke-VMSSH -N $Arg1 }
    "dev"        { Invoke-Dev -ComposeArgs $composeArgs }
    "test"       { Invoke-Test }
    "rebuild"    { Invoke-Rebuild -ComposeArgs $composeArgs }
    "brand-list" {
        Write-Host "Available brands:" -ForegroundColor Cyan
        Write-Host ""
        Invoke-BrandList
        Write-Host ""
    }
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
