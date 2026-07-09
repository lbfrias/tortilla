# Create all VMs for Tortilla lab environment
# Usage: .\create-vms.ps1

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
. "$VMDir\config.ps1"
. "$ScriptDir\common.ps1"

# Track created VMs
$script:CreatedVMs = @()

# Track VMs created in THIS run (for rollback on failure)
$script:VMsCreatedThisRun = @()

# Flag to prevent recursive cleanup
$script:CleanupInProgress = $false
$script:FailedVMs = @()

function Invoke-Rollback {
    if ($script:CleanupInProgress) {
        return
    }
    $script:CleanupInProgress = $true

    if ($script:VMsCreatedThisRun.Count -eq 0) {
        Write-Log "No VMs to roll back"
        return
    }

    Write-Section -Title "ROLLBACK: Cleaning up VMs created during this run" -Color "Yellow"
    Write-LogError "VM creation failed - rolling back $($script:VMsCreatedThisRun.Count) VM(s)"

    $rollbackFailed = $false

    foreach ($vm in $script:VMsCreatedThisRun) {
        Write-Log "Rolling back VM: $($vm.Name)"

        # Check if VM exists (uses Test-VMExists from common.ps1)
        if (Test-VMExists -Name $vm.Name) {
            # Power off VM
            & VBoxManage controlvm $vm.Name poweroff 2>$null
            Start-Sleep -Seconds 2

            # Unregister and delete
            $result = & VBoxManage unregistervm $vm.Name --delete 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-Log "Successfully rolled back: $($vm.Name)"
            } else {
                Write-LogError "Failed to roll back VM: $($vm.Name)"
                $rollbackFailed = $true
            }
        }
    }

    if ($rollbackFailed) {
        Write-LogError "Some VMs could not be rolled back. Manual cleanup may be required."
        Write-LogError "Run: .\run.ps1 vm-clean"
    } else {
        Write-Log "Rollback complete - system restored to clean state"
    }
}

function Write-LogWarning {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] WARNING: $Message" -ForegroundColor Yellow
}

function Test-DiskSpace {
    Write-Log "Checking available disk space..."
    
    # Get VirtualBox default machine folder
    $vboxProps = & VBoxManage list systemproperties 2>$null
    $vboxFolder = ($vboxProps | Where-Object { $_ -match "Default machine folder:" }) -replace "Default machine folder:\s*", ""
    
    if (-not $vboxFolder) {
        Write-LogWarn "Could not determine VirtualBox machine folder, skipping disk space check"
        return $true
    }
    
    # Find the drive letter from the VirtualBox folder path
    $checkPath = $vboxFolder
    while (-not (Test-Path $checkPath) -and $checkPath.Length -gt 3) {
        $checkPath = Split-Path -Parent $checkPath
    }
    
    if (-not $checkPath -or $checkPath.Length -lt 2) {
        $checkPath = $env:USERPROFILE
    }
    
    # Get drive letter
    $driveLetter = (Resolve-Path $checkPath).Path.Substring(0, 1)
    
    # Get available space in MB using Get-PSDrive
    try {
        $drive = Get-PSDrive -Name $driveLetter -ErrorAction Stop
        $availableMB = [math]::Floor($drive.Free / 1MB)
    } catch {
        Write-LogWarn "Could not determine available disk space, skipping check"
        return $true
    }
    
    # Calculate required space: VM_COUNT * VM_DISK_SIZE_MB + 500MB buffer for ISO/temp files
    $isoBufferMB = 500
    $requiredMB = ($VM_COUNT * $VM_DISK_SIZE_MB) + $isoBufferMB
    $safetyMarginMB = $requiredMB * 2
    
    Write-Log "  VirtualBox folder:   $vboxFolder"
    Write-Log "  Available space:     ${availableMB}MB"
    Write-Log "  Required space:      ${requiredMB}MB ($VM_COUNT VMs x ${VM_DISK_SIZE_MB}MB + ${isoBufferMB}MB buffer)"
    Write-Log "  Recommended space:   ${safetyMarginMB}MB (2x required for safety)"
    
    if ($availableMB -lt $requiredMB) {
        Write-LogError "Insufficient disk space! Available: ${availableMB}MB, Required: ${requiredMB}MB"
        Write-LogError "Free up space or reduce VM_COUNT/VM_DISK_SIZE_MB"
        return $false
    } elseif ($availableMB -lt $safetyMarginMB) {
        Write-LogWarn "Low disk space! Available: ${availableMB}MB, Recommended: ${safetyMarginMB}MB"
        Write-LogWarn "VM creation will proceed, but consider freeing up space for reliable operation"
    } else {
        Write-Log "  Status:              OK (sufficient space available)"
    }
    
    return $true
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
    $baseVdi = Get-BaseVdiPath -VMDir $VMDir
    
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
        [string]$VmIp,
        [bool]$Silent = $false
    )
    
    if (-not $Silent) {
        Write-Section -Title "Creating VM: $Name"
    }
    
    # Check if VM exists (uses Test-VMExists and Get-VMState from common.ps1)
    if (Test-VMExists -Name $Name) {
        $vmState = Get-VMState -Name $Name
        
        if ($vmState -eq "poweroff") {
            if (-not $Silent) { Write-Log "VM '$Name' is powered off, starting..." }
            & VBoxManage startvm $Name --type headless
        } elseif ($vmState -eq "running") {
            if (-not $Silent) { Write-Log "VM '$Name' already exists and is running, skipping..." }
        } else {
            if (-not $Silent) { Write-Log "VM '$Name' already exists (state: $vmState), skipping..." }
        }
        # Existing VM, not created this run - don't add to rollback list
        return $true
    }
    
    # This is a new VM - will be tracked for rollback
    if ($Silent) {
        & "$ScriptDir\create-vm.ps1" -Name $Name -SshPort $SshPort -VmIp $VmIp 2>&1 | Out-Null
    } else {
        & "$ScriptDir\create-vm.ps1" -Name $Name -SshPort $SshPort -VmIp $VmIp
    }
    
    $success = ($LASTEXITCODE -eq 0)
    
    # Track this VM for rollback (whether success or partial failure)
    $script:VMsCreatedThisRun += @{ Name = $Name; SshPort = $SshPort; VmIp = $VmIp }
    
    return $success
}

# Create VMs in parallel using PowerShell jobs
function New-VMsParallel {
    Write-Section "Creating VMs in parallel ($VM_COUNT VMs)"
    
    $jobs = @()
    $vmInfoList = @()
    
    # Build VM info list first (uses helper functions from common.ps1)
    for ($i = 1; $i -le $VM_COUNT; $i++) {
        $vmInfoList += @{
            Name = Get-VMName -Index $i
            SshPort = Get-SSHPort -Index $i
            VmIp = Get-VMIp -Index $i
        }
    }
    
    # Start all VM creation jobs in background
    foreach ($vmInfo in $vmInfoList) {
        Write-Log "Starting background job for: $($vmInfo.Name)"
        
        $job = Start-Job -ScriptBlock {
            param($ScriptDir, $Name, $SshPort, $VmIp)
            
            try {
                # Check if VM exists
                $vmCheck = & VBoxManage showvminfo $Name --machinereadable 2>$null
                if ($LASTEXITCODE -eq 0) {
                    $stateLine = $vmCheck | Where-Object { $_ -match '^VMState=' }
                    $vmState = if ($stateLine -match 'VMState="([^"]+)"') { $matches[1] } else { "unknown" }
                    
                    if ($vmState -eq "poweroff") {
                        & VBoxManage startvm $Name --type headless | Out-Null
                    }
                    return @{ Success = $true; Name = $Name; Message = "VM already exists"; IsNewVM = $false }
                }
                
                # Create VM
                & "$ScriptDir\create-vm.ps1" -Name $Name -SshPort $SshPort -VmIp $VmIp 2>&1 | Out-Null
                
                if ($LASTEXITCODE -eq 0) {
                    return @{ Success = $true; Name = $Name; Message = "Created successfully"; IsNewVM = $true }
                } else {
                    return @{ Success = $false; Name = $Name; Message = "Creation failed with exit code $LASTEXITCODE"; IsNewVM = $true }
                }
            } catch {
                return @{ Success = $false; Name = $Name; Message = $_.Exception.Message; IsNewVM = $true }
            }
        } -ArgumentList $ScriptDir, $vmInfo.Name, $vmInfo.SshPort, $vmInfo.VmIp
        
        $jobs += @{
            Job = $job
            VmInfo = $vmInfo
        }
    }
    
    Write-Log "All $VM_COUNT VM creation jobs started, waiting for completion..."
    Write-Host ""
    
    # Wait for all jobs and collect results
    foreach ($jobInfo in $jobs) {
        $result = Receive-Job -Job $jobInfo.Job -Wait
        Remove-Job -Job $jobInfo.Job
        
        if ($result.Success) {
            Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] " -NoNewline
            Write-Host "✓ $($jobInfo.VmInfo.Name) created successfully" -ForegroundColor Green
            $script:CreatedVMs += $jobInfo.VmInfo
            # Track new VMs for rollback
            if ($result.IsNewVM) {
                $script:VMsCreatedThisRun += $jobInfo.VmInfo
            }
        } else {
            Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] " -NoNewline
            Write-Host "✗ $($jobInfo.VmInfo.Name) creation failed: $($result.Message)" -ForegroundColor Red
            $script:FailedVMs += $jobInfo.VmInfo.Name
            # Track partially created VM for rollback (check if it exists)
            $vmCheck = & VBoxManage showvminfo $jobInfo.VmInfo.Name --machinereadable 2>$null
            if ($LASTEXITCODE -eq 0) {
                $script:VMsCreatedThisRun += $jobInfo.VmInfo
            }
        }
    }
    
    Write-Host ""
    if ($script:FailedVMs.Count -gt 0) {
        Write-LogError "Some VMs failed to create: $($script:FailedVMs -join ', ')"
        Write-Log "Successfully created: $($script:CreatedVMs.Count)/$VM_COUNT VMs"
    } else {
        Write-Log "All $VM_COUNT VMs created successfully!"
    }
}

# Create VMs sequentially (original behavior) - uses helper functions from common.ps1
function New-VMsSequential {
    for ($i = 1; $i -le $VM_COUNT; $i++) {
        $name = Get-VMName -Index $i
        $sshPort = Get-SSHPort -Index $i
        $vmIp = Get-VMIp -Index $i
        
        New-SingleVM -Name $name -SshPort $sshPort -VmIp $vmIp
        $script:CreatedVMs += @{ Name = $name; SshPort = $sshPort; VmIp = $vmIp }
    }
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
    Write-Log "  Parallel Creation:   $PARALLEL_VM_CREATION"
    
    $creationFailed = $false
    
    try {
        # Check disk space before proceeding
        if (-not (Test-DiskSpace)) {
            throw "Insufficient disk space"
        }
        
        # Ensure base image exists
        Confirm-BaseImage
        
        # Create VMs (parallel or sequential based on config)
        if ($PARALLEL_VM_CREATION) {
            New-VMsParallel
        } else {
            New-VMsSequential
        }
        
        # Check for failures
        if ($script:FailedVMs.Count -gt 0) {
            $creationFailed = $true
            throw "VM creation failed: $($script:FailedVMs.Count) VM(s) failed"
        }
        
        # Wait for SSH
        if ($script:CreatedVMs.Count -gt 0) {
            $sshReady = Wait-AllVMsReady
            if (-not $sshReady) {
                $creationFailed = $true
                throw "SSH connectivity check failed"
            }
        }
        
        # Print summary
        Write-Summary
        
        Write-Section "VM creation complete!"
        
        # Clear rollback list on success - VMs should persist
        $script:VMsCreatedThisRun = @()
    }
    catch {
        Write-LogError "VM creation failed: $_"
        $creationFailed = $true
        throw
    }
    finally {
        # Only rollback if creation failed
        if ($creationFailed -and $script:VMsCreatedThisRun.Count -gt 0) {
            Invoke-Rollback
        }
    }
}

# Run main with error handling
try {
    Start-Main
}
catch {
    Write-LogError "Fatal error: $_"
    exit 1
}
