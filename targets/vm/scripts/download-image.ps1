# Download and prepare Debian cloud image for VirtualBox VMs
# Usage: .\download-image.ps1

$ErrorActionPreference = "Stop"

# Get script directory and load config
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
. "$VMDir\config.ps1"

function Write-Log {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
}

function Write-LogError {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] ERROR: $Message" -ForegroundColor Red
}

function Get-HostArchitecture {
    $arch = $env:PROCESSOR_ARCHITECTURE
    switch ($arch) {
        "AMD64" { return "amd64" }
        "ARM64" { return "arm64" }
        default {
            Write-LogError "Unsupported architecture: $arch"
            exit 1
        }
    }
}

function Start-ImageDownload {
    $arch = Get-HostArchitecture
    Write-Log "Detected host architecture: $arch"
    
    # Set image URL based on architecture
    $imageUrl = if ($arch -eq "amd64") { $IMAGE_URL_AMD64 } else { $IMAGE_URL_ARM64 }
    
    # Define file paths
    $cacheDir = Join-Path $VMDir $CACHE_DIR
    $vdiFile = Join-Path $cacheDir "debian-13-$arch.vdi"
    $rawFile = Join-Path $cacheDir "debian-13-$arch.raw"
    
    # Ensure cache directory exists
    if (-not (Test-Path $cacheDir)) {
        New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
    }
    
    # Check if VDI already exists
    if (Test-Path $vdiFile) {
        Write-Log "VDI image already exists: $vdiFile"
        Write-Log "Skipping download. Delete the file to re-download."
        return
    }
    
    # Check if raw image is cached
    if (Test-Path $rawFile) {
        Write-Log "Using cached image: $rawFile"
    } else {
        Write-Log "Downloading Debian 13 cloud image ($arch)..."
        Write-Log "URL: $imageUrl"
        
        $maxRetries = 3
        $success = $false
        
        for ($retry = 1; $retry -le $maxRetries; $retry++) {
            Write-Log "Download attempt $retry/$maxRetries..."
            try {
                # Use BITS for resumable download, fallback to Invoke-WebRequest
                $ProgressPreference = 'SilentlyContinue'  # Speed up download
                Invoke-WebRequest -Uri $imageUrl -OutFile $rawFile -UseBasicParsing
                $success = $true
                Write-Log "Download complete: $rawFile"
                break
            } catch {
                Write-Log "Download attempt $retry failed: $_"
                if (Test-Path $rawFile) { Remove-Item $rawFile -Force }
                Start-Sleep -Seconds 5
            }
        }
        
        if (-not $success) {
            Write-LogError "Failed to download image after $maxRetries attempts"
            exit 1
        }
    }
    
    # Convert raw image to VDI format
    Write-Log "Converting raw image to VDI format..."
    try {
        & VBoxManage convertfromraw $rawFile $vdiFile --format VDI
        if ($LASTEXITCODE -ne 0) { throw "VBoxManage conversion failed" }
        Write-Log "Conversion complete: $vdiFile"
    } catch {
        Write-LogError "Failed to convert image to VDI: $_"
        if (Test-Path $vdiFile) { Remove-Item $vdiFile -Force }
        exit 1
    }
    
    # Keep raw cached for faster rebuilds
    Write-Log "Keeping raw image cached: $rawFile"
    
    # Resize VDI to configured disk size
    Write-Log "Resizing VDI to $VM_DISK_SIZE_MB MB..."
    try {
        & VBoxManage modifymedium disk $vdiFile --resize $VM_DISK_SIZE_MB 2>$null
        Write-Log "Resize complete"
    } catch {
        Write-Log "Note: VDI resize skipped (not supported on this VirtualBox version)"
    }
    
    Write-Log "Debian 13 cloud image ($arch) ready: $vdiFile"
}

# Run main function
Start-ImageDownload
