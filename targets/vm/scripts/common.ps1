# Common functions for Tortilla VM scripts (PowerShell)
# Dot-source this file in other scripts: . "$ScriptDir\common.ps1"

# Prevent double-sourcing
if ($script:TortillaCommonSourced) { return }
$script:TortillaCommonSourced = $true

# ============================================================================
# Logging Functions
# ============================================================================

function Write-Log {
    <#
    .SYNOPSIS
    Log an informational message with timestamp.
    #>
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
}

function Write-LogError {
    <#
    .SYNOPSIS
    Log an error message with timestamp in red.
    #>
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] ERROR: $Message" -ForegroundColor Red
}

function Write-LogWarn {
    <#
    .SYNOPSIS
    Log a warning message with timestamp in yellow.
    #>
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] WARNING: $Message" -ForegroundColor Yellow
}

function Write-Section {
    <#
    .SYNOPSIS
    Print a section header with decorative borders.
    #>
    param(
        [string]$Title,
        [string]$Color = "Cyan"
    )
    Write-Host ""
    Write-Host "==============================================" -ForegroundColor $Color
    Write-Host $Title -ForegroundColor $Color
    Write-Host "==============================================" -ForegroundColor $Color
    Write-Host ""
}

# ============================================================================
# Architecture Detection
# ============================================================================

function Get-HostArchitecture {
    <#
    .SYNOPSIS
    Detect host architecture and return normalized name (amd64 or arm64).
    #>
    $arch = $env:PROCESSOR_ARCHITECTURE
    switch ($arch) {
        "AMD64" { return "amd64" }
        "ARM64" { return "arm64" }
        default {
            Write-LogError "Unsupported architecture: $arch"
            throw "Unsupported architecture: $arch"
        }
    }
}

# ============================================================================
# VM Naming & Calculation
# ============================================================================

function Get-VMName {
    <#
    .SYNOPSIS
    Generate VM name from prefix and index.
    .EXAMPLE
    Get-VMName -Index 1  # Returns: tortilla-node-1
    #>
    param([int]$Index)
    return "$VM_NAME_PREFIX-$Index"
}

function Get-SSHPort {
    <#
    .SYNOPSIS
    Calculate SSH port for a given VM index.
    .EXAMPLE
    Get-SSHPort -Index 1  # Returns: 2210 (default)
    #>
    param([int]$Index)
    return $VM_SSH_PORT_START + $Index - 1
}

function Get-VMIp {
    <#
    .SYNOPSIS
    Calculate internal IP for a given VM index.
    .EXAMPLE
    Get-VMIp -Index 1  # Returns: 192.168.100.11 (default)
    #>
    param([int]$Index)
    return "$VM_INTERNAL_IP_PREFIX.$($Index + 10)"
}

# ============================================================================
# Validation Functions
# ============================================================================

function Test-VirtualBox {
    <#
    .SYNOPSIS
    Check if VirtualBox is installed.
    .OUTPUTS
    Returns $true if VBoxManage is available, $false otherwise.
    #>
    $vbox = Get-Command VBoxManage -ErrorAction SilentlyContinue
    return $null -ne $vbox
}

function Assert-VirtualBox {
    <#
    .SYNOPSIS
    Require VirtualBox to be installed, exit if not.
    #>
    if (-not (Test-VirtualBox)) {
        Write-LogError "VBoxManage not found. Please install VirtualBox."
        exit 1
    }
}

function Test-VMExists {
    <#
    .SYNOPSIS
    Check if a VM exists in VirtualBox.
    #>
    param([string]$Name)
    $null = & VBoxManage showvminfo $Name 2>$null
    return $LASTEXITCODE -eq 0
}

function Get-VMState {
    <#
    .SYNOPSIS
    Get the state of a VM (running, poweroff, etc.).
    #>
    param([string]$Name)
    
    $vmInfo = & VBoxManage showvminfo $Name --machinereadable 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    
    $stateLine = $vmInfo | Where-Object { $_ -match '^VMState=' }
    if ($stateLine -match 'VMState="([^"]+)"') {
        return $matches[1]
    }
    return "unknown"
}

function Get-BaseVdiPath {
    <#
    .SYNOPSIS
    Get the path to the base VDI for the current architecture.
    #>
    param([string]$VMDir)
    
    $arch = Get-HostArchitecture
    $cacheDir = if ($CACHE_DIR -match '^[/\\]' -or $CACHE_DIR -match '^[A-Za-z]:') {
        $CACHE_DIR
    } else {
        Join-Path $VMDir $CACHE_DIR
    }
    
    return Join-Path $cacheDir "debian-13-$arch.vdi"
}

function Assert-BaseVdi {
    <#
    .SYNOPSIS
    Require base VDI to exist, exit if not.
    #>
    param([string]$VMDir)
    
    $baseVdi = Get-BaseVdiPath -VMDir $VMDir
    
    if (-not (Test-Path $baseVdi)) {
        Write-LogError "Base VDI not found: $baseVdi"
        Write-LogError "Run download-image.ps1 first to create the base image."
        exit 1
    }
    
    return $baseVdi
}

# ============================================================================
# Docker Compose Helpers
# ============================================================================

function Test-ContainerRunning {
    <#
    .SYNOPSIS
    Check if a Docker container is running.
    #>
    param(
        [string]$Container,
        [string]$ComposeFile = "docker-compose.yml"
    )
    
    $output = docker compose -f $ComposeFile ps $Container 2>$null
    return $output -match "running"
}

# ============================================================================
# VirtualBox Media Helpers
# ============================================================================

function Clear-StaleMediaReferences {
    <#
    .SYNOPSIS
    Clear stale VirtualBox media references for a given VDI path.
    #>
    param([string]$VdiPath)
    
    $hdds = & VBoxManage list hdds 2>$null
    if (-not $hdds) { return }
    
    $currentUuid = ""
    foreach ($line in $hdds -split "`n") {
        if ($line -match "^UUID:\s*(.+)$") {
            $currentUuid = $Matches[1].Trim()
        } elseif ($line -match "^Location:\s*(.+)$") {
            $location = $Matches[1].Trim()
            if ($location -eq $VdiPath) {
                & VBoxManage closemedium disk $currentUuid 2>$null
            }
        }
    }
}
