# Download and prepare Debian cloud image for VirtualBox VMs
# Usage: .\download-image.ps1

$ErrorActionPreference = "Stop"

# Get script directory and load config + common functions
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
. "$VMDir\config.ps1"
. "$ScriptDir\common.ps1"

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
                # Use WebClient with progress reporting for large files
                $webClient = New-Object System.Net.WebClient
                $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
                $lastBytes = 0
                $lastTime = $stopwatch.ElapsedMilliseconds
                
                # Register progress event handler
                $progressHandler = {
                    param($sender, $e)
                    $now = $script:stopwatch.ElapsedMilliseconds
                    $elapsed = $now - $script:lastTime
                    
                    # Update speed every 500ms to avoid flicker
                    if ($elapsed -ge 500 -or $e.ProgressPercentage -eq 100) {
                        $bytesReceived = $e.BytesReceived
                        $totalBytes = $e.TotalBytesToReceive
                        $bytesPerSec = 0
                        
                        if ($elapsed -gt 0) {
                            $bytesDelta = $bytesReceived - $script:lastBytes
                            $bytesPerSec = ($bytesDelta / $elapsed) * 1000
                        }
                        
                        # Format sizes
                        $receivedMB = [math]::Round($bytesReceived / 1MB, 1)
                        $totalMB = [math]::Round($totalBytes / 1MB, 1)
                        $speedMBs = [math]::Round($bytesPerSec / 1MB, 2)
                        
                        # Build progress bar
                        $percent = $e.ProgressPercentage
                        $barWidth = 30
                        $filled = [math]::Floor($barWidth * $percent / 100)
                        $empty = $barWidth - $filled
                        $bar = ('=' * $filled) + ('-' * $empty)
                        
                        # Write progress on same line
                        $status = "`r  [$bar] $percent% - $receivedMB/$totalMB MB @ $speedMBs MB/s    "
                        Write-Host $status -NoNewline
                        
                        $script:lastBytes = $bytesReceived
                        $script:lastTime = $now
                    }
                }
                
                $webClient.add_DownloadProgressChanged($progressHandler)
                
                # Download asynchronously to allow progress events
                $downloadTask = $webClient.DownloadFileTaskAsync($imageUrl, $rawFile)
                
                # Wait for completion
                while (-not $downloadTask.IsCompleted) {
                    Start-Sleep -Milliseconds 100
                }
                
                # Check for errors
                if ($downloadTask.IsFaulted) {
                    throw $downloadTask.Exception.InnerException
                }
                
                $stopwatch.Stop()
                $webClient.Dispose()
                
                Write-Host ""  # New line after progress
                $totalTime = [math]::Round($stopwatch.Elapsed.TotalSeconds, 1)
                Write-Log "Download complete in ${totalTime}s: $rawFile"
                $success = $true
                break
            } catch {
                Write-Host ""  # New line if progress was shown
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
