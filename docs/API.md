# Tortilla API Documentation

## Overview

Tortilla provides a validation API that allows lab tasks to be verified by executing commands on the SSH target (container or VM). This API is implemented as Vite middleware and runs alongside the frontend development server.

The validation system enables:
- Automated checking of student work
- Real-time feedback on task completion
- Secure command execution via SSH

---

## Endpoint: POST /api/validate

Executes a shell command on the SSH target and returns the output.

### Request

**URL:** `/api/validate`  
**Method:** `POST`  
**Content-Type:** `application/json`

**Body:**

```json
{
  "command": "string (required)"
}
```

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `command` | string | Yes | Shell command to execute on the SSH target |

### Response

**Success Response (200 OK):**

```json
{
  "success": true,
  "output": "command output here",
  "exitCode": 0
}
```

| Field | Type | Description |
|-------|------|-------------|
| `success` | boolean | `true` if exit code is 0, `false` otherwise |
| `output` | string | Combined stdout and stderr output (trimmed) |
| `exitCode` | number | Shell exit code of the command |

**Example - Command succeeded:**

```json
{
  "success": true,
  "output": "PASS",
  "exitCode": 0
}
```

**Example - Command failed:**

```json
{
  "success": false,
  "output": "cat: /nonexistent: No such file or directory",
  "exitCode": 1
}
```

### Error Responses

**400 Bad Request - Missing command:**

```json
{
  "error": "Command is required"
}
```

**400 Bad Request - Invalid JSON:**

```json
{
  "error": "Invalid JSON",
  "details": "Unexpected token..."
}
```

**405 Method Not Allowed:**

```json
{
  "error": "Method not allowed"
}
```

**500 Internal Server Error - SSH/execution error:**

```json
{
  "success": false,
  "output": "Error message",
  "exitCode": -1
}
```

**504 Gateway Timeout - Connection timeout:**

```json
{
  "success": false,
  "output": "Connection timeout to test-ssh",
  "exitCode": -1
}
```

---

## How It Works

1. **Request received**: The Vite middleware intercepts POST requests to `/api/validate`
2. **SSH connection**: Opens an SSH connection to the target host (default: `test-ssh:22`)
3. **Command execution**: Runs the provided command as the configured user
4. **Output capture**: Collects both stdout and stderr into a single output string
5. **Response**: Returns exit code, success status, and trimmed output

### Validation Logic in Frontend

The frontend (`App.tsx`) determines pass/fail using this logic:

```typescript
if (task.validation.expectedOutput) {
  // If expectedOutput is defined, compare output
  passed = result.output.trim() === task.validation.expectedOutput.trim();
} else {
  // If no expectedOutput, just check exit code
  passed = result.success;
}
```

### Timeouts

- **SSH connection timeout**: 10 seconds (`readyTimeout`)
- **Overall request timeout**: 15 seconds

---

## Configuration

The SSH connection is configured in `frontend/vite.config.ts`:

| Setting | Default | Description |
|---------|---------|-------------|
| Host | `test-ssh` | SSH target hostname (Docker service name) |
| Port | `22` | SSH port |
| Username | `student` | SSH username |
| Password | `student` | SSH password |

### Environment-Specific Configuration

For **container targets** (default):
- The `test-ssh` Docker service is used
- Connection is via Docker network

For **VM targets**:
- VMs are accessible via port forwarding (e.g., `localhost:2210` for VM 1)
- Configure SSH settings based on VM setup

> **Note**: To change credentials, update both the SSH target configuration and `vite.config.ts`.

---

## Example Usage

### Using curl

**Basic validation:**

```bash
curl -X POST http://localhost:3000/api/validate \
  -H "Content-Type: application/json" \
  -d '{"command": "echo hello"}'
```

**Response:**

```json
{"success":true,"output":"hello","exitCode":0}
```

**Check if a file exists:**

```bash
curl -X POST http://localhost:3000/api/validate \
  -H "Content-Type: application/json" \
  -d '{"command": "test -f ~/.bashrc && echo PASS || echo FAIL"}'
```

**Response:**

```json
{"success":true,"output":"PASS","exitCode":0}
```

**Check directory contents:**

```bash
curl -X POST http://localhost:3000/api/validate \
  -H "Content-Type: application/json" \
  -d '{"command": "ls -la /home/student"}'
```

### Using JavaScript fetch

```javascript
const response = await fetch('/api/validate', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    command: 'whoami',
  }),
});

const result = await response.json();
console.log(result);
// { success: true, output: "student", exitCode: 0 }
```

---

## Lab Task Validation Examples

When authoring labs, use validation commands that return clear pass/fail results:

**Check file exists:**

```yaml
validation:
  command: "test -f ~/myfile.txt && echo PASS || echo FAIL"
  expectedOutput: "PASS"
```

**Check file contains text:**

```yaml
validation:
  command: "grep -q 'hello world' ~/myfile.txt && echo PASS || echo FAIL"
  expectedOutput: "PASS"
```

**Check command output:**

```yaml
validation:
  command: "cat ~/answer.txt"
  expectedOutput: "42"
```

**Check service is running:**

```yaml
validation:
  command: "systemctl is-active nginx"
  expectedOutput: "active"
```

---

## Security Considerations

- Commands run as the configured SSH user (default: `student`)
- The SSH target is isolated in a container or VM
- No shell escaping is applied—commands run as-is
- Use dedicated lab environments; do not expose to untrusted users

---

## Troubleshooting

### Connection timeout

If you receive a 504 timeout:
1. Check that the SSH target is running: `docker compose ps test-ssh`
2. Verify SSH is accessible: `docker compose exec test-ssh sh -c "echo OK"`
3. Check Docker network connectivity

### Authentication failed

If SSH authentication fails:
1. Verify credentials in `vite.config.ts` match the target
2. Check SSH target user configuration
3. Restart the SSH target: `docker compose restart test-ssh`

### Command not found

If commands fail with "not found":
1. Use absolute paths for commands
2. Check the target's PATH configuration
3. Ensure required packages are installed on the target
