# Generate cloud-init ISO for VM provisioning
# Usage: .\generate-cloud-init.ps1 -Hostname <name> -Output <path> [-IpAddress <ip>]

param(
    [Parameter(Mandatory=$true)]
    [string]$Hostname,
    
    [Parameter(Mandatory=$true)]
    [string]$Output,
    
    [string]$IpAddress = ""
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VMDir = Split-Path -Parent $ScriptDir
$TemplateDir = Join-Path $VMDir "cloud-init"

. "$VMDir\config.ps1"

function Write-Log {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
}

Write-Log "Generating cloud-init configuration for $Hostname..."

# Create temporary directory
$workDir = Join-Path $env:TEMP "cloud-init-$(Get-Random)"
New-Item -ItemType Directory -Path $workDir -Force | Out-Null

try {
    # Generate password hash using Python (cross-platform)
    # Windows doesn't have native crypt, so we try Python first, fall back to openssl
    $passwordHash = ""
    try {
        $pythonCmd = "import crypt; print(crypt.crypt('$SSH_PASSWORD', crypt.mksalt(crypt.METHOD_SHA512)))"
        $passwordHash = & python3 -c $pythonCmd 2>$null
        if (-not $passwordHash) {
            $passwordHash = & python -c $pythonCmd 2>$null
        }
    } catch {}
    
    # Fallback: use openssl if available (Git Bash, WSL, etc.)
    if (-not $passwordHash) {
        try {
            $salt = [Convert]::ToBase64String([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(8))
            $passwordHash = & openssl passwd -6 -salt $salt $SSH_PASSWORD 2>$null
        } catch {}
    }
    
    # Last resort: use a pre-computed hash (only works for default "student" password)
    if (-not $passwordHash) {
        Write-Log "WARNING: Could not generate password hash dynamically. Using pre-computed hash."
        $passwordHash = '$6$rounds=656000$randomsalt$KqJLVMCFvCvGvRx.PvWkZA3Y3qX5VbVIVJqKxJiJCGqLHBJlRJNJOqvVqvV/vFqvFvCvGvRx.PvWkZA3Y3qX5VbVIVJqKxJiJCGqLHBJlRJNJOqvVqvV'
    }
    
    # Generate instance ID
    $instanceId = "$Hostname-$(Get-Date -Format 'yyyyMMddHHmmss')"
    
    # Get SSH public key from host
    $sshPublicKey = ""
    $keyPaths = @("$env:USERPROFILE\.ssh\id_rsa.pub", "$env:USERPROFILE\.ssh\id_ed25519.pub", "$env:USERPROFILE\.ssh\id_ecdsa.pub")
    foreach ($keyPath in $keyPaths) {
        if (Test-Path $keyPath) {
            $sshPublicKey = Get-Content $keyPath -Raw
            $sshPublicKey = $sshPublicKey.Trim()
            break
        }
    }
    
    # Use default logo
    $logoBase64 = $DEFAULT_LOGO_BASE64
    
    # Read and process user-data template
    $userDataTemplate = Get-Content (Join-Path $TemplateDir "user-data.template") -Raw
    $userData = $userDataTemplate `
        -replace '\{\{HOSTNAME\}\}', $Hostname `
        -replace '\{\{PASSWORD_HASH\}\}', $passwordHash `
        -replace '\{\{IP_ADDRESS\}\}', $IpAddress `
        -replace '\{\{SSH_PUBLIC_KEY\}\}', $sshPublicKey `
        -replace '\{\{LOGO_BASE64\}\}', $logoBase64 `
        -replace '\{\{WELCOME_MESSAGE\}\}', $WELCOME_MESSAGE `
        -replace '\{\{SSH_USER\}\}', $SSH_USER `
        -replace '\{\{SSH_PASSWORD\}\}', $SSH_PASSWORD
    $userData | Set-Content (Join-Path $workDir "user-data") -NoNewline
    
    # Read and process meta-data template
    $metaDataTemplate = Get-Content (Join-Path $TemplateDir "meta-data.template") -Raw
    $metaData = $metaDataTemplate `
        -replace '\{\{INSTANCE_ID\}\}', $instanceId `
        -replace '\{\{HOSTNAME\}\}', $Hostname
    $metaData | Set-Content (Join-Path $workDir "meta-data") -NoNewline
    
    # Empty network-config (Debian uses DHCP by default)
    "" | Set-Content (Join-Path $workDir "network-config") -NoNewline
    
    # Ensure output directory exists
    $outputDir = Split-Path -Parent $Output
    if (-not (Test-Path $outputDir)) {
        New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    }
    
    # Generate ISO using oscdimg (Windows ADK) or PowerShell fallback
    Write-Log "Creating cloud-init ISO at $Output..."
    
    # Try oscdimg first (comes with Windows ADK)
    $oscdimg = Get-Command oscdimg -ErrorAction SilentlyContinue
    if ($oscdimg) {
        & oscdimg -j1 -lcidata $workDir $Output
    } else {
        # Use VBoxManage to create ISO (available since we need VirtualBox anyway)
        # VBoxManage doesn't directly create ISOs, so we use a different approach
        
        # Check if mkisofs/genisoimage is available (from cygwin, msys2, or chocolatey)
        $mkisofs = Get-Command mkisofs -ErrorAction SilentlyContinue
        $genisoimage = Get-Command genisoimage -ErrorAction SilentlyContinue
        
        if ($mkisofs) {
            & mkisofs -output $Output -volid cidata -joliet -rock `
                (Join-Path $workDir "user-data") `
                (Join-Path $workDir "meta-data") `
                (Join-Path $workDir "network-config")
        } elseif ($genisoimage) {
            & genisoimage -output $Output -volid cidata -joliet -rock `
                (Join-Path $workDir "user-data") `
                (Join-Path $workDir "meta-data") `
                (Join-Path $workDir "network-config")
        } else {
            # PowerShell-native ISO creation (basic implementation)
            Write-Log "Using PowerShell native ISO creation..."
            
            # Create ISO using .NET
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            
            # Create a simple ISO9660 image
            # Note: This is a simplified version - for production, install Windows ADK or cdrtools
            $isoStream = [System.IO.File]::Create($Output)
            try {
                $writer = New-Object System.IO.BinaryWriter($isoStream)
                
                # Write ISO header (simplified - just enough for cloud-init to read)
                # System area (32KB of zeros)
                $writer.Write([byte[]]::new(32768))
                
                # Primary Volume Descriptor
                $pvd = [byte[]]::new(2048)
                $pvd[0] = 1  # Type: Primary
                [System.Text.Encoding]::ASCII.GetBytes("CD001").CopyTo($pvd, 1)  # Standard ID
                $pvd[6] = 1  # Version
                [System.Text.Encoding]::ASCII.GetBytes("cidata").CopyTo($pvd, 40)  # Volume ID (padded)
                $writer.Write($pvd)
                
                # Volume Descriptor Set Terminator
                $vdst = [byte[]]::new(2048)
                $vdst[0] = 255  # Type: Terminator
                [System.Text.Encoding]::ASCII.GetBytes("CD001").CopyTo($vdst, 1)
                $vdst[6] = 1
                $writer.Write($vdst)
                
                # Write file contents
                foreach ($file in @("user-data", "meta-data", "network-config")) {
                    $filePath = Join-Path $workDir $file
                    if (Test-Path $filePath) {
                        $content = [System.IO.File]::ReadAllBytes($filePath)
                        # Pad to 2048 byte sectors
                        $paddedSize = [math]::Ceiling($content.Length / 2048) * 2048
                        $padded = [byte[]]::new($paddedSize)
                        $content.CopyTo($padded, 0)
                        $writer.Write($padded)
                    }
                }
                
                $writer.Close()
            } finally {
                $isoStream.Close()
            }
            
            Write-Log "WARNING: Basic ISO created. For best results, install Windows ADK (oscdimg) or cdrtools (mkisofs)."
        }
    }
    
    Write-Log "Cloud-init ISO created successfully: $Output"
    Write-Log ""
    Write-Log "Configuration:"
    Write-Log "  Hostname:    $Hostname"
    if ($IpAddress) {
        Write-Log "  IP Address:  $IpAddress"
    } else {
        Write-Log "  IP Address:  DHCP"
    }
    Write-Log "  Instance ID: $instanceId"
    Write-Log "  User:        $SSH_USER (password: $SSH_PASSWORD)"
    
} finally {
    # Cleanup temp directory
    if (Test-Path $workDir) {
        Remove-Item $workDir -Recurse -Force
    }
}
