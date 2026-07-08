#!/usr/bin/env bash
#
# Wait for SSH to become available (tries both password and key auth)
# Usage: wait-for-ssh.sh <host> [port] [timeout_seconds]
#
set -euo pipefail

HOST="${1:-}"
PORT="${2:-22}"
TIMEOUT="${3:-300}"

if [[ -z "$HOST" ]]; then
    echo "Usage: $0 <host> [port] [timeout_seconds]"
    echo "Example: $0 localhost 2210 300"
    exit 1
fi

echo "Waiting for SSH on ${HOST}:${PORT} (timeout: ${TIMEOUT}s)..."

start_time=$(date +%s)
while true; do
    current_time=$(date +%s)
    elapsed=$((current_time - start_time))
    
    if [[ $elapsed -ge $TIMEOUT ]]; then
        echo "Timeout waiting for SSH on ${HOST}:${PORT}"
        exit 1
    fi
    
    # Check port first
    if nc -z -w 2 "$HOST" "$PORT" 2>/dev/null; then
        # Try password auth first
        if sshpass -p student ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
           -o ConnectTimeout=5 -o PreferredAuthentications=password -p "$PORT" student@"$HOST" "exit 0" 2>/dev/null; then
            echo "SSH is ready on ${HOST}:${PORT} (${elapsed}s) - password auth"
            exit 0
        fi
        # Try key auth as fallback
        if ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
           -o ConnectTimeout=5 -o BatchMode=yes -p "$PORT" student@"$HOST" "exit 0" 2>/dev/null; then
            echo "SSH is ready on ${HOST}:${PORT} (${elapsed}s) - key auth"
            exit 0
        fi
    fi
    
    echo "  Still waiting... (${elapsed}s elapsed)"
    sleep 10
done
