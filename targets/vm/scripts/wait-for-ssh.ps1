# Wait for SSH to become available
# Usage: .\wait-for-ssh.ps1 -HostName <host> -Port <port> [-Timeout <seconds>] [-RetryInterval <seconds>]
# Returns: $true if SSH is ready, $false if timeout
#
# Uses SSH_TIMEOUT_SECONDS and SSH_RETRY_INTERVAL from config.ps1 if available

param(
    [Parameter(Mandatory=$true)]
    [string]$HostName,
    
    [int]$Port = 22,
    
    [int]$Timeout = 0,
    
    [int]$RetryInterval = 0
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path (Split-Path -Parent $scriptDir) "config.ps1"

# Source config if available
if (Test-Path $configPath) {
    . $configPath
}

# Apply defaults from config or hardcoded values
if ($Timeout -eq 0) {
    $Timeout = if ($script:SSH_TIMEOUT_SECONDS) { $script:SSH_TIMEOUT_SECONDS } else { 300 }
}
if ($RetryInterval -eq 0) {
    $RetryInterval = if ($script:SSH_RETRY_INTERVAL) { $script:SSH_RETRY_INTERVAL } else { 5 }
}

Write-Host "Waiting for SSH on ${HostName}:${Port} (timeout: ${Timeout}s, retry every ${RetryInterval}s)..."

$startTime = Get-Date

while ($true) {
    $elapsed = [math]::Round(((Get-Date) - $startTime).TotalSeconds)
    
    if ($elapsed -ge $Timeout) {
        Write-Host "Timeout waiting for SSH on ${HostName}:${Port} after ${Timeout}s"
        return $false
    }
    
    # Try to connect to SSH port
    try {
        $tcpClient = New-Object System.Net.Sockets.TcpClient
        $connectTask = $tcpClient.ConnectAsync($HostName, $Port)
        
        if ($connectTask.Wait(5000)) {
            if ($tcpClient.Connected) {
                $tcpClient.Close()
                
                # Port is open, try SSH connection
                $sshResult = & ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL `
                    -o ConnectTimeout=5 -o BatchMode=yes -o PreferredAuthentications=none `
                    -p $Port "test@$HostName" 2>&1
                
                # SSH will fail auth but if we get "Permission denied" it means SSH is up
                if ($sshResult -match "Permission denied" -or $sshResult -match "publickey") {
                    Write-Host "SSH is ready on ${HostName}:${Port} (${elapsed}s)"
                    return $true
                }
            }
        }
        $tcpClient.Close()
    } catch {
        # Connection failed, continue waiting
    }
    
    Write-Host -NoNewline "`r  Waiting for SSH... ${elapsed}/${Timeout}s"
    Start-Sleep -Seconds $RetryInterval
}
