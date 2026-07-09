#!/usr/bin/env bash
#
# Wait for SSH to become available (tries both password and key auth)
# Usage: wait-for-ssh.sh <host> [port] [timeout_seconds] [retry_interval]
#
# Uses SSH_TIMEOUT_SECONDS and SSH_RETRY_INTERVAL from config.sh if available
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source config if available (for SSH_TIMEOUT_SECONDS and SSH_RETRY_INTERVAL defaults)
if [[ -f "${SCRIPT_DIR}/../config.sh" ]]; then
    source "${SCRIPT_DIR}/../config.sh"
fi

HOST="${1:-}"
PORT="${2:-22}"
TIMEOUT="${3:-${SSH_TIMEOUT_SECONDS:-300}}"
RETRY_INTERVAL="${4:-${SSH_RETRY_INTERVAL:-5}}"

if [[ -z "$HOST" ]]; then
    echo "Usage: $0 <host> [port] [timeout_seconds] [retry_interval]"
    echo "Example: $0 localhost 2210 300 5"
    echo ""
    echo "Environment variables:"
    echo "  SSH_TIMEOUT_SECONDS  - Max wait time (default: 300)"
    echo "  SSH_RETRY_INTERVAL   - Seconds between retries (default: 5)"
    exit 1
fi

echo "Waiting for SSH on ${HOST}:${PORT} (timeout: ${TIMEOUT}s, retry every ${RETRY_INTERVAL}s)..."

start_time=$(date +%s)
while true; do
    current_time=$(date +%s)
    elapsed=$((current_time - start_time))
    
    if [[ $elapsed -ge $TIMEOUT ]]; then
        echo "Timeout waiting for SSH on ${HOST}:${PORT} after ${TIMEOUT}s"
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
    
    printf "  Waiting for SSH... %d/%ds\r" "$elapsed" "$TIMEOUT"
    sleep "$RETRY_INTERVAL"
done
