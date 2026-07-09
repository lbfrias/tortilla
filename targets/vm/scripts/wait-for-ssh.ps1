# Wait for SSH to become available
# Usage: .\wait-for-ssh.ps1 -Host <host> -Port <port> [-Timeout <seconds>]
# Returns: $true if SSH is ready, $false if timeout

param(
    [Parameter(Mandatory=$true)]
    [string]$HostName,
    
    [int]$Port = 22,
    
    [int]$Timeout = 300
)

$ErrorActionPreference = "Stop"

Write-Host "Waiting for SSH on ${HostName}:${Port} (timeout: ${Timeout}s)..."

$startTime = Get-Date

while ($true) {
    $elapsed = ((Get-Date) - $startTime).TotalSeconds
    
    if ($elapsed -ge $Timeout) {
        Write-Host "Timeout waiting for SSH on ${HostName}:${Port}"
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
                    Write-Host "SSH is ready on ${HostName}:${Port} ($([math]::Round($elapsed))s)"
                    return $true
                }
            }
        }
        $tcpClient.Close()
    } catch {
        # Connection failed, continue waiting
    }
    
    Write-Host "  Still waiting... ($([math]::Round($elapsed))s elapsed)"
    Start-Sleep -Seconds 10
}
