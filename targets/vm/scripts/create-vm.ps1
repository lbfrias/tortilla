# Create a single VirtualBox VM for Tortilla lab
# Usage: .\create-vm.ps1 -Name <name> -SshPort <port> -VmIp <ip>

param(
    [Parameter(Mandatory=$true)]
    [string]$Name,
    
    [Parameter(Mandatory=$true)]
    [int]$SshPort,
    
    [Parameter(Mandatory=$true)]
    [string]$VmIp
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
. "$VMDir\config.ps1"
. "$ScriptDir\common.ps1"

function Test-Prerequisites {
    Write-Log "Checking prerequisites..."
    
    Assert-VirtualBox
    
    $baseVdi = Assert-BaseVdi -VMDir $VMDir
    
    # Clear stale VirtualBox media references
    Clear-StaleMediaReferences -VdiPath $baseVdi
    
    Write-Log "Prerequisites OK"
}

function New-TortillaVM {
    $arch = Get-HostArchitecture
    
    $baseVdi = Get-BaseVdiPath -VMDir $VMDir
    $vmOutputDir = Join-Path $VMDir $OUTPUT_DIR $Name
    $vmVdi = Join-Path $vmOutputDir "$Name.vdi"
    $cloudInitIso = Join-Path $vmOutputDir "cloud-init.iso"
    
    # Check if VM already exists (uses Test-VMExists from common.ps1)
    if (Test-VMExists -Name $Name) {
        Write-LogError "VM '$Name' already exists"
        Write-LogError "Use: VBoxManage unregistervm '$Name' --delete"
        exit 1
    }
    
    # Create VM output directory
    Write-Log "Creating VM directory: $vmOutputDir"
    New-Item -ItemType Directory -Path $vmOutputDir -Force | Out-Null
    
    # Clone the base VDI
    Write-Log "Cloning base VDI..."
    & VBoxManage clonemedium disk $baseVdi $vmVdi
    if ($LASTEXITCODE -ne 0) { throw "Failed to clone VDI" }
    Write-Log "Cloned VDI: $vmVdi"
    
    # Resize disk if configured
    if ($VM_DISK_SIZE_MB -gt 0) {
        Write-Log "Resizing disk to ${VM_DISK_SIZE_MB}MB..."
        & VBoxManage modifymedium disk $vmVdi --resize $VM_DISK_SIZE_MB 2>$null
        if ($LASTEXITCODE -ne 0) {
            Write-Log "Note: Disk resize skipped (target may be smaller than source)"
        }
    }
    
    # Generate cloud-init ISO
    Write-Log "Generating cloud-init ISO..."
    & "$ScriptDir\generate-cloud-init.ps1" -Hostname $Name -IpAddress $VmIp -Output $cloudInitIso
    
    # Create VM
    Write-Log "Creating VM: $Name"
    
    $ostype = if ($arch -eq "arm64") { "Debian_arm64" } else { "Debian_64" }
    $basefolder = Join-Path $VMDir $OUTPUT_DIR
    
    & VBoxManage createvm --name $Name --ostype $ostype --register --basefolder $basefolder
    if ($LASTEXITCODE -ne 0) { throw "Failed to create VM" }
    
    # Configure VM resources
    Write-Log "Configuring VM resources..."
    & VBoxManage modifyvm $Name `
        --cpus $VM_CPUS `
        --memory $VM_MEMORY_MB `
        --vram 16 `
        --graphicscontroller vmsvga `
        --firmware efi `
        --boot1 disk `
        --boot2 dvd `
        --boot3 none `
        --boot4 none
    
    # Configure networking
    Write-Log "Configuring NAT (host SSH) + Internal Network (VM-to-VM)..."
    & VBoxManage modifyvm $Name `
        --nic1 nat `
        --natpf1 "ssh,tcp,,$SshPort,,22" `
        --nic2 intnet `
        --intnet2 $VM_INTERNAL_NET
    
    # Add storage controller
    Write-Log "Adding storage controller..."
    & VBoxManage storagectl $Name `
        --name "SATA" `
        --add sata `
        --controller IntelAhci `
        --portcount 2
    
    # Attach boot disk
    Write-Log "Attaching boot disk..."
    & VBoxManage storageattach $Name `
        --storagectl "SATA" `
        --port 0 `
        --device 0 `
        --type hdd `
        --medium $vmVdi
    
    # Attach cloud-init ISO
    Write-Log "Attaching cloud-init ISO..."
    & VBoxManage storageattach $Name `
        --storagectl "SATA" `
        --port 1 `
        --device 0 `
        --type dvddrive `
        --medium $cloudInitIso
    
    # Start VM
    $vmMode = if ($env:VM_GUI -eq "true") { "gui" } else { "headless" }
    Write-Log "Starting VM in $vmMode mode..."
    & VBoxManage startvm $Name --type $vmMode
    
    Write-Log ""
    Write-Log "=========================================="
    Write-Log "VM created and started successfully!"
    Write-Log "=========================================="
    Write-Log ""
    Write-Log "VM Details:"
    Write-Log "  Name:     $Name"
    Write-Log "  SSH Port: $SshPort (localhost:$SshPort -> VM:22)"
    Write-Log "  CPUs:     $VM_CPUS"
    Write-Log "  Memory:   ${VM_MEMORY_MB}MB"
    Write-Log ""
    Write-Log "SSH Access (after cloud-init completes):"
    Write-Log "  ssh -p $SshPort $SSH_USER@localhost"
    Write-Log "  Password: $SSH_PASSWORD"
    Write-Log ""
    Write-Log "Note: Cloud-init may take 2-3 minutes to complete."
}

# Main
Test-Prerequisites
New-TortillaVM
