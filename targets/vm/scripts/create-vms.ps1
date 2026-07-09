# Create all VMs for Tortilla lab environment
# Usage: .\create-vms.ps1

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
. "$VMDir\config.ps1"

# Track created VMs
$script:CreatedVMs = @()

function Write-Log {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
}

function Write-LogError {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] ERROR: $Message" -ForegroundColor Red
}

function Write-Section {
    param([string]$Title)
    Write-Host ""
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host $Title -ForegroundColor Cyan
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host ""
}

function Get-HostArchitecture {
    $arch = $env:PROCESSOR_ARCHITECTURE
    switch ($arch) {
        "AMD64" { return "amd64" }
        "ARM64" { return "arm64" }
        default { return "amd64" }
    }
}

function Confirm-BaseImage {
    $arch = Get-HostArchitecture
    $baseVdi = Join-Path $VMDir $CACHE_DIR "debian-13-$arch.vdi"
    
    if (-not (Test-Path $baseVdi)) {
        Write-Section "Base image not found, downloading..."
        & "$ScriptDir\download-image.ps1"
    } else {
        Write-Log "Base image found: $baseVdi"
    }
}

function New-SingleVM {
    param(
        [string]$Name,
        [int]$SshPort,
        [string]$VmIp
    )
    
    Write-Section "Creating VM: $Name"
    
    # Check if VM exists
    $vmInfo = & VBoxManage showvminfo $Name --machinereadable 2>$null
    if ($LASTEXITCODE -eq 0) {
        # VM exists - check if it's running or powered off
        $stateLine = $vmInfo | Where-Object { $_ -match '^VMState=' }
        $vmState = if ($stateLine -match 'VMState="([^"]+)"') { $matches[1] } else { "unknown" }
        
        if ($vmState -eq "poweroff") {
            Write-Log "VM '$Name' is powered off, starting..."
            & VBoxManage startvm $Name --type headless
        } elseif ($vmState -eq "running") {
            Write-Log "VM '$Name' already exists and is running, skipping..."
        } else {
            Write-Log "VM '$Name' already exists (state: $vmState), skipping..."
        }
        $script:CreatedVMs += @{ Name = $Name; SshPort = $SshPort; VmIp = $VmIp }
        return
    }
    
    & "$ScriptDir\create-vm.ps1" -Name $Name -SshPort $SshPort -VmIp $VmIp
    
    $script:CreatedVMs += @{ Name = $Name; SshPort = $SshPort; VmIp = $VmIp }
}

function Wait-AllVMsReady {
    Write-Section "Waiting for SSH connectivity on all VMs..."
    
    $timeout = 300
    $allReady = $true
    
    foreach ($vm in $script:CreatedVMs) {
        Write-Log "Checking SSH on $($vm.Name) (localhost:$($vm.SshPort))..."
        
        $ready = & "$ScriptDir\wait-for-ssh.ps1" -Host "localhost" -Port $vm.SshPort -Timeout $timeout
        if (-not $ready) {
            Write-LogError "Failed to connect to $($vm.Name) (localhost:$($vm.SshPort))"
            $allReady = $false
        }
    }
    
    if (-not $allReady) {
        Write-LogError "Some VMs did not become SSH-ready in time"
        return $false
    }
    
    Write-Log "All VMs are SSH-ready!"
    return $true
}

function Write-Summary {
    Write-Section "Tortilla Lab VM Summary"
    
    Write-Host "Configuration:"
    Write-Host "  VM Count:            $VM_COUNT"
    Write-Host "  Name Prefix:         $VM_NAME_PREFIX"
    Write-Host "  Internal Network:    $VM_INTERNAL_NET ($VM_INTERNAL_IP_PREFIX.0/24)"
    Write-Host ""
    Write-Host "VM Resources:"
    Write-Host "  CPUs per VM:         $VM_CPUS"
    Write-Host "  Memory per VM:       ${VM_MEMORY_MB}MB"
    Write-Host ""
    Write-Host "Created VMs:"
    Write-Host "  +----------------------------+------------------+--------------------------+"
    Write-Host "  | Name                       | Internal IP      | SSH Access               |"
    Write-Host "  +----------------------------+------------------+--------------------------+"
    
    foreach ($vm in $script:CreatedVMs) {
        $nameCol = $vm.Name.PadRight(26)
        $ipCol = $vm.VmIp.PadRight(16)
        $sshCol = "localhost:$($vm.SshPort)".PadRight(14)
        Write-Host "  | $nameCol | $ipCol | $sshCol |"
    }
    
    Write-Host "  +----------------------------+------------------+--------------------------+"
    Write-Host ""
    Write-Host "VM-to-VM Communication:"
    Write-Host "  VMs can reach each other via their internal IPs (${VM_INTERNAL_IP_PREFIX}.x)"
    Write-Host ""
    Write-Host "SSH Access (Username: student, Password: student):"
    
    foreach ($vm in $script:CreatedVMs) {
        Write-Host "  ssh -p $($vm.SshPort) student@localhost  # $($vm.Name) ($($vm.VmIp))"
    }
    
    Write-Host ""
    Write-Host "Management Commands:"
    Write-Host "  Stop all VMs:    .\run.ps1 vm-down (from repo root)"
    Write-Host "  VM status:       .\run.ps1 vm-status"
    Write-Host "  Clean up:        .\run.ps1 vm-clean"
}

function Start-Main {
    Write-Section "Creating Tortilla Lab VMs"
    
    Write-Log "Configuration:"
    Write-Log "  VM Count:            $VM_COUNT"
    Write-Log "  Name Prefix:         $VM_NAME_PREFIX"
    Write-Log "  CPUs per VM:         $VM_CPUS"
    Write-Log "  Memory per VM:       ${VM_MEMORY_MB}MB"
    Write-Log "  Internal Network:    $VM_INTERNAL_NET ($VM_INTERNAL_IP_PREFIX.0/24)"
    Write-Log "  SSH Port Start:      $VM_SSH_PORT_START"
    
    # Ensure base image exists
    Confirm-BaseImage
    
    # Create VMs
    for ($i = 1; $i -le $VM_COUNT; $i++) {
        $name = "$VM_NAME_PREFIX-$i"
        $sshPort = $VM_SSH_PORT_START + $i - 1
        $vmIp = "$VM_INTERNAL_IP_PREFIX.$($i + 10)"
        
        New-SingleVM -Name $name -SshPort $sshPort -VmIp $vmIp
    }
    
    # Wait for SSH
    if ($script:CreatedVMs.Count -gt 0) {
        Wait-AllVMsReady
    }
    
    # Print summary
    Write-Summary
    
    Write-Section "VM creation complete!"
}

# Run main
Start-Main
