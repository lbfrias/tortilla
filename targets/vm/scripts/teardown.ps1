# Tear down all Tortilla lab VMs and clean up resources
# Usage: .\teardown.ps1 [-KeepImages] [-RemoveNetwork]

param(
    [switch]$KeepImages,
    [switch]$RemoveNetwork
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
. "$VMDir\config.ps1"

# Track cleanup
$script:DeletedVMs = @()
$script:SkippedVMs = @()
$script:CleanedOutput = $false
$script:CleanedCache = $false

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
    Write-Host "==============================================" -ForegroundColor Yellow
    Write-Host $Title -ForegroundColor Yellow
    Write-Host "==============================================" -ForegroundColor Yellow
    Write-Host ""
}

function Test-VMExists {
    param([string]$VmName)
    $result = & VBoxManage showvminfo $VmName 2>$null
    return $LASTEXITCODE -eq 0
}

function Stop-VMPower {
    param([string]$VmName)
    Write-Log "Powering off VM: $VmName"
    & VBoxManage controlvm $VmName poweroff 2>$null
    Start-Sleep -Seconds 2
}

function Remove-VM {
    param([string]$VmName)
    
    if (-not (Test-VMExists $VmName)) {
        Write-Log "VM does not exist, skipping: $VmName"
        $script:SkippedVMs += $VmName
        return
    }
    
    Write-Log "Deleting VM: $VmName"
    
    # Power off first
    Stop-VMPower $VmName
    
    # Unregister and delete
    $result = & VBoxManage unregistervm $VmName --delete 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Log "Successfully deleted: $VmName"
        $script:DeletedVMs += $VmName
    } else {
        Write-LogError "Failed to delete VM: $VmName - $result"
    }
}

function Clear-OrphanedMedia {
    Write-Log "Cleaning orphaned VirtualBox media entries..."
    
    $cleaned = 0
    $hdds = & VBoxManage list hdds 2>$null
    
    if ($hdds) {
        $currentUuid = ""
        $currentLocation = ""
        
        foreach ($line in $hdds -split "`n") {
            if ($line -match "^UUID:\s*(.+)$") {
                $currentUuid = $Matches[1].Trim()
            } elseif ($line -match "^Location:\s*(.+)$") {
                $currentLocation = $Matches[1].Trim()
                
                if ($currentLocation -match "tortilla" -or $currentLocation -match $VM_NAME_PREFIX) {
                    if (-not (Test-Path $currentLocation)) {
                        Write-Log "Removing orphaned media entry: $currentLocation"
                        & VBoxManage closemedium disk $currentUuid 2>$null
                        $cleaned++
                    }
                }
            }
        }
    }
    
    if ($cleaned -gt 0) {
        Write-Log "Cleaned $cleaned orphaned media entries"
    } else {
        Write-Log "No orphaned media entries found"
    }
}

function Clear-OutputDirectory {
    $outputPath = Join-Path $VMDir "output"
    
    if (Test-Path $outputPath) {
        $files = Get-ChildItem $outputPath -Recurse -File
        
        if ($files.Count -gt 0) {
            Write-Log "Cleaning output directory: $outputPath ($($files.Count) files)"
            Remove-Item "$outputPath\*" -Recurse -Force
            $script:CleanedOutput = $true
        } else {
            Write-Log "Output directory is empty: $outputPath"
        }
    } else {
        Write-Log "Output directory does not exist: $outputPath"
    }
}

function Clear-CacheDirectory {
    $cachePath = Join-Path $VMDir "cache"
    
    if (Test-Path $cachePath) {
        # Only delete intermediate files, keep VDI
        $imgFiles = Get-ChildItem $cachePath -Filter "*.img" -File -ErrorAction SilentlyContinue
        $vdiFiles = Get-ChildItem $cachePath -Filter "*.vdi" -File -ErrorAction SilentlyContinue
        
        if ($imgFiles.Count -gt 0) {
            Write-Log "Cleaning intermediate IMG files: $($imgFiles.Count)"
            $imgFiles | Remove-Item -Force
            $script:CleanedCache = $true
        }
        
        if ($vdiFiles.Count -gt 0) {
            Write-Log "Preserved in cache: $($vdiFiles.Count) golden VDI"
        } else {
            Write-Log "Cache directory is empty"
        }
    } else {
        Write-Log "Cache directory does not exist: $cachePath"
    }
}

function Write-Summary {
    Write-Section "TEARDOWN SUMMARY"
    
    Write-Host "VMs Deleted: $($script:DeletedVMs.Count)"
    foreach ($vm in $script:DeletedVMs) {
        Write-Host "  - $vm"
    }
    
    if ($script:SkippedVMs.Count -gt 0) {
        Write-Host ""
        Write-Host "VMs Skipped (did not exist): $($script:SkippedVMs.Count)"
        foreach ($vm in $script:SkippedVMs) {
            Write-Host "  - $vm"
        }
    }
    
    Write-Host ""
    Write-Host "Directories:"
    if ($script:CleanedOutput) {
        Write-Host "  - output/: Cleaned"
    } else {
        Write-Host "  - output/: No action needed"
    }
    
    if ($KeepImages) {
        Write-Host "  - cache/:  Preserved (-KeepImages)"
    } elseif ($script:CleanedCache) {
        Write-Host "  - cache/:  Cleaned"
    } else {
        Write-Host "  - cache/:  No action needed"
    }
    
    Write-Host ""
    Write-Host "Network:"
    if ($RemoveNetwork) {
        Write-Host "  - Internal networks are automatically cleaned up"
    } else {
        Write-Host "  - Preserved (use -RemoveNetwork to delete)"
    }
    
    Write-Host ""
    Write-Log "Teardown complete"
}

function Start-Main {
    Write-Section "TORTILLA LAB TEARDOWN"
    
    Write-Log "Configuration:"
    Write-Log "  VM count: $VM_COUNT"
    Write-Log "  Name prefix: $VM_NAME_PREFIX"
    Write-Log "  Keep images: $KeepImages"
    Write-Log "  Remove network: $RemoveNetwork"
    
    # Build list of VMs
    $vmList = @()
    for ($i = 1; $i -le $VM_COUNT; $i++) {
        $vmList += "$VM_NAME_PREFIX-$i"
    }
    
    Write-Section "DELETING VMs"
    
    foreach ($vmName in $vmList) {
        Remove-VM $vmName
    }
    
    Write-Section "CLEANING VIRTUALBOX REGISTRY"
    
    Clear-OrphanedMedia
    
    Write-Section "CLEANING UP FILES"
    
    Clear-OutputDirectory
    
    if (-not $KeepImages) {
        Clear-CacheDirectory
    } else {
        Write-Log "Preserving cache directory (-KeepImages specified)"
    }
    
    # Print summary
    Write-Summary
}

# Run main
Start-Main
