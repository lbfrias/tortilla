# 🌮 Tortilla

> *The ultimate learning shell, paired perfectly with Guacamole.*

A browser-based lab environment for interactive training and exercises, featuring SSH access powered by Apache Guacamole and a customizable React frontend.

## Key Features

- **Browser-based SSH** — Apache Guacamole provides secure terminal access via WebSocket
- **Split-pane Interface** — Lab instructions and terminal side-by-side with resizable layout
- **Automated Validation** — Tasks include SSH-based validation commands with progress tracking
- **Customizable Branding** — Colors, logos, and fonts configurable via environment variables
- **Light/Dark Mode** — Theme toggle with localStorage persistence
- **Session Persistence** — Stay logged in across page refreshes (1-hour token expiry)
- **Pre-flight Checks** — Validates Docker, VirtualBox, and port availability before startup
- **Health Checks** — All services include health checks with proper dependency ordering
- **Error Boundaries** — Graceful error handling with loading states in the frontend
- **Accessibility** — ARIA labels, keyboard navigation, and screen reader support

### Screenshots

**Login Page**
![Login Page](assets/login.png "Login page")

**Sample Lab Exercise**
![Sample Lab Exercise](assets/lab.png "Sample lab exercise")

---

## Architecture

```
Browser ──► React Frontend (:3000) ──┬──► Guacamole (:8080) ──► guacd ──► SSH Target
                                     │
                                     └──► /api/validate ──────────────► SSH Target
                                                │
                                           PostgreSQL (:5432)
```

| Service | Purpose |
|---------|---------|
| **frontend** | React app with lab instructions + terminal |
| **guacamole** | WebSocket tunnel + REST API for SSH |
| **guacd** | Protocol proxy (SSH, RDP, VNC) |
| **postgres** | User accounts + connections |
| **test-ssh** | SSH target container (or VMs) |

> **Note:** For detailed architecture with data flows and diagrams, see [ARCHITECTURE.md](ARCHITECTURE.md).
> For multi-node VM setup, see [targets/README.md](targets/README.md).

---

## Quick Start

### Prerequisites

- Docker Desktop or Docker Engine with Docker Compose
- macOS, Linux, or Windows with WSL2

### Start Tortilla

```bash
git clone https://github.com/lbfrias/tortilla.git
cd tortilla
./run.sh up          # Start with container target
```

On Windows: `.\run.ps1 up`

### Access the Application

| URL | Description |
|-----|-------------|
| http://localhost:3000 | Frontend (lab interface) |
| http://localhost:8080/guacamole | Guacamole admin |

**Login**: `student` / `student`

### Run Script Commands

| Command | Description |
|---------|-------------|
| `up` | Start Tortilla with container SSH target |
| `down` | Stop all services |
| `vm-up` | Start with VM targets (requires VirtualBox) |
| `vm-clean` | Stop services, remove volumes, and destroy VMs |
| `dev` | Start in development mode (hot reload) |
| `test` | Run frontend tests |
| `clean` | Stop services and remove volumes |
| `--dry-run` | Show what would be done without executing |
| `--verbose` | Enable verbose output (or set `DEBUG=1`) |

Run `./run.sh help` for all available commands.

---

## Project Structure

```
tortilla/
├── docker-compose.yml          # Main services
├── docker-compose.vm.yml       # VM mode configuration
├── run.sh / run.ps1            # CLI scripts
│
├── frontend/                   # React + Vite application
│   ├── src/                    # Source code
│   └── tests/                  # Vitest tests
│
├── targets/                    # SSH backends
│   ├── container/              # Alpine SSH container (default)
│   └── vm/                     # VirtualBox VMs (multi-node)
│
├── guacamole/                  # PostgreSQL init scripts
├── labs/                       # Lab pack definitions
├── branding/                   # Custom branding assets
└── assets/                     # Documentation screenshots
```

---

## Documentation

| Guide | Description |
|-------|-------------|
| [Frontend Development](./frontend/README.md) | Components, state management, styling |
| [Lab Packs](./labs/README.md) | Creating and configuring lab exercises |
| [Lab Authoring Guide](./docs/LAB_AUTHORING.md) | In-depth guide for writing lab content |
| [Validation API](./docs/API.md) | REST API for task validation |
| [Architecture](./ARCHITECTURE.md) | System architecture and component design |
| [Branding](./branding/README.md) | Custom logos, colors, fonts |
| [Targets](./targets/README.md) | SSH backends (container vs VM) |
| [AGENTS.md](./AGENTS.md) | Technical reference for AI agents |

---

## Configuration

All configuration is in `docker-compose.yml`. Edit the `frontend` service's `environment` section:

```yaml
frontend:
  environment:
    # Lab Content
    VITE_LABS_URL: "/labs/examples/template/labs.yaml"
    
    # App Identity
    VITE_APP_NAME: "My Training Lab"
    VITE_ORG_NAME: "ACME Corp"
    
    # Colors & Logos
    VITE_PRIMARY_COLOR: "#FF6200"
    VITE_LOGO_URL: "/images/my-logo.svg"
```

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| **Lab Content** | | |
| `VITE_LABS_URL` | URL to lab pack YAML file | `""` (built-in labs) |
| **App Identity** | | |
| `VITE_APP_NAME` | Application title | `Tortilla` |
| `VITE_ORG_NAME` | Organization name | `""` |
| **Colors** | | |
| `VITE_PRIMARY_COLOR` | Primary brand color (hex) | `#0891B2` |
| `VITE_PRIMARY_COLOR_HOVER` | Hover state color | (auto-darkened) |
| **Logos** | | |
| `VITE_LOGO_URL` | Logo image path | `/images/logo.svg` |
| `VITE_LOGO_WHITE_URL` | White/inverted logo | `/images/logo-white.svg` |
| `VITE_FAVICON_URL` | Browser favicon | `/favicon.ico` |
| `VITE_SHOW_ORG_LOGO` | Show logo in header | `true` |
| **Typography** | | |
| `VITE_FONT_DISPLAY` | Heading font name | (system fonts) |
| `VITE_FONT_BODY` | Body text font name | (system fonts) |
| `VITE_FONT_MONO` | Monospace font for code/terminal | (system fonts) |
| `VITE_CUSTOM_CSS` | URL to custom CSS | (none) |

After changing configuration:
```bash
docker compose up -d --force-recreate frontend
```

### VM Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `VM_COUNT` | `3` | Number of VMs to create |
| `VM_MEMORY_MB` | `2048` | Memory per VM |
| `VM_CPUS` | `2` | CPUs per VM |
| `VM_DISK_SIZE_MB` | `10240` | Disk size per VM |
| `PARALLEL_VM_CREATION` | `false` | Create VMs in parallel (faster but higher resource usage) |
| `SSH_TIMEOUT_SECONDS` | `300` | Timeout for SSH availability checks |
| `SSH_RETRY_INTERVAL` | `5` | Seconds between SSH retry attempts |

Example: `VM_COUNT=5 VM_MEMORY_MB=4096 ./run.sh vm-up`

For faster VM creation on powerful machines:
```bash
PARALLEL_VM_CREATION=true VM_COUNT=3 ./run.sh vm-up
```

### SSH Target Credentials

The default credentials for both the web app and SSH targets are `student/student`. Override via environment variables:

| Variable | Default | Description |
|----------|---------|-------------|
| `SSH_USER` | `student` | SSH username for targets |
| `SSH_PASSWORD` | `student` | SSH password for targets |

**Container target:**
```bash
SSH_USER=labuser SSH_PASSWORD=secret docker compose up -d --build
```

**VM target:**
```bash
SSH_USER=labuser SSH_PASSWORD=secret ./run.sh vm-up
```

> **Note:** After changing credentials, reset the database to apply Guacamole user changes:
> ```bash
> docker compose down -v && docker compose up -d
> ```

---

## Development

### Containerized Development

**All development should use containers.** Avoid running `npm` commands directly on your host machine.

```bash
# Start development environment
docker compose up -d

# Apply environment variable changes
docker compose up -d --force-recreate frontend

# View logs
docker compose logs -f frontend
```

### Running Tests

```bash
# Quick way using run script
./run.sh test

# Or using docker compose directly
docker compose -f docker-compose.test.yml run --rm frontend npm run test:run

# Run specific test file
docker compose -f docker-compose.test.yml run --rm frontend npx vitest run tests/components/Login.test.tsx
```

### Hot Reload

For active development with hot reload, use the dev command:

```bash
./run.sh dev
```

Changes to files in `frontend/src/` will automatically trigger a browser refresh.

---

## Troubleshooting

### Container Won't Start

**Symptoms:** Services fail to start, exit immediately, or show errors.

1. **Check Docker is running:**
   ```bash
   docker info
   ```

2. **Check for port conflicts:**
   ```bash
   # Check if ports are already in use
   lsof -i :3000    # Frontend
   lsof -i :8080    # Guacamole
   ```

3. **View startup errors:**
   ```bash
   docker compose ps -a          # See all container states
   docker compose logs postgres  # Check database init
   docker compose logs guacamole # Check Guacamole startup
   ```

4. **Reset and rebuild:**
   ```bash
   docker compose down -v        # Remove containers and volumes
   docker compose up -d --build  # Rebuild and start fresh
   ```

### Terminal Not Connecting

**Symptoms:** Terminal shows "Connecting..." forever, WebSocket errors in console, or blank terminal.

1. **Verify all services are healthy:**
   ```bash
   docker compose ps
   # All services should show "healthy" status
   ```

2. **Check Guacamole token issues:**
   ```bash
   # Test Guacamole API directly
   curl -s http://localhost:8080/guacamole/api/tokens \
     -d "username=student&password=student"
   ```

3. **Check guacd (protocol proxy) is running:**
   ```bash
   docker compose logs guacd
   docker compose exec guacd nc -z localhost 4822 && echo "guacd OK"
   ```

4. **Verify SSH connection exists in database:**
   ```bash
   docker compose exec postgres psql -U guacamole_user -d guacamole_db \
     -c "SELECT connection_name FROM guacamole_connection;"
   ```

5. **Reset database to recreate default connection:**
   ```bash
   docker compose down -v
   docker compose up -d
   ```

### Validation Not Working

**Symptoms:** "Validate" button fails, shows errors, or always returns incorrect results.

1. **Check test-ssh container is running:**
   ```bash
   docker compose exec test-ssh whoami  # Should return "root"
   docker compose exec test-ssh su - student -c "whoami"  # Should return "student"
   ```

2. **Test SSH connectivity from validation API perspective:**
   ```bash
   # Frontend uses ssh2 to connect to test-ssh:22
   docker compose exec frontend nc -z test-ssh 22 && echo "SSH reachable"
   ```

3. **Check validation API logs:**
   ```bash
   docker compose logs frontend | grep -i "validation\|ssh\|error"
   ```

4. **Verify lab has real validation enabled:**
   - Check that `useRealValidation: true` is set in the lab definition
   - Labs with `useRealValidation: false` use mock validation (70% pass rate)

5. **Test validation command manually:**
   ```bash
   docker compose exec test-ssh su - student -c "your-validation-command"
   ```

### VM Mode Issues

**Symptoms:** VMs don't create, can't connect to VM terminals, or port conflicts.

1. **Verify VirtualBox is installed and working:**
   ```bash
   VBoxManage --version
   VBoxManage list vms
   ```

2. **Check VM status:**
   ```bash
   ./run.sh vm-status
   ```

3. **Check for SSH port conflicts:**
   ```bash
   # Default VM SSH ports start at 2210
   lsof -i :2210
   lsof -i :2211
   lsof -i :2212
   ```

4. **Test SSH to VM directly:**
   ```bash
   ./run.sh vm-ssh 1  # Connect to first VM
   # Or manually:
   ssh -p 2210 student@localhost -o StrictHostKeyChecking=no
   ```

5. **Check cloud-init completed on VM:**
   ```bash
   ./run.sh vm-ssh 1
   sudo cat /var/log/cloud-init-output.log
   ```

6. **Clean up and recreate VMs:**
   ```bash
   ./run.sh vm-clean   # Destroys VMs and removes volumes
   ./run.sh vm-up      # Creates fresh VMs
   ```

### Branding Not Applying

**Symptoms:** Custom colors, logos, or fonts don't appear after configuration changes.

1. **Verify environment variables are set:**
   ```bash
   docker compose exec frontend printenv | grep VITE_
   ```

2. **Restart frontend to apply env var changes:**
   ```bash
   docker compose up -d --force-recreate frontend
   ```

3. **Check branding files exist (for branded deployments):**
   ```bash
   ./run.sh brand-list
   ls -la branding/<your-brand>/
   # Should have: docker-compose.yml, config.env, public/ folder
   ```

4. **Clear browser cache:** Cached CSS/JS may override new branding. Hard refresh with `Ctrl+Shift+R` or clear browser cache.

5. **Check custom asset paths:**
   ```bash
   # If using custom logos, verify they're accessible
   curl -I http://localhost:3000/images/your-logo.svg
   ```

### Health Check Failures

**Symptoms:** Containers stuck in "starting" state, dependency errors, or services restarting.

1. **Check which services are unhealthy:**
   ```bash
   docker compose ps
   docker inspect --format='{{.State.Health.Status}}' tortilla-postgres-1
   ```

2. **PostgreSQL health issues:**
   ```bash
   docker compose logs postgres
   # Common fix: remove corrupted volume
   docker compose down -v
   docker compose up -d
   ```

3. **Guacamole waiting on dependencies:**
   ```bash
   # Guacamole requires postgres AND guacd to be healthy
   docker compose logs guacamole | tail -20
   docker compose restart guacamole
   ```

4. **Frontend health check failing:**
   ```bash
   docker compose logs frontend
   # Check if Vite is running
   docker compose exec frontend wget -qO- http://localhost:3000/
   ```

5. **Increase health check timeouts (slow machines):**
   Health checks have `start_period` delays. On slow machines, services may timeout before fully starting. Wait 60+ seconds after `docker compose up -d` before assuming failure.

### General Debug Commands

```bash
# View all logs
docker compose logs -f

# View specific service logs
docker compose logs -f frontend guacamole

# Check resource usage
docker stats

# Shell into a container
docker compose exec frontend sh
docker compose exec test-ssh sh

# Verify network connectivity between services
docker compose exec frontend ping -c 2 guacamole
docker compose exec guacamole ping -c 2 test-ssh
```

---

## License

MIT License - See [LICENSE](./LICENSE) for details.

## References

- [Apache Guacamole Documentation](https://guacamole.apache.org/doc/gug/)
- [Guacamole REST API](https://guacamole.apache.org/doc/gug/guacamole-rest-api.html)
- [guacamole-common-js](https://github.com/apache/guacamole-client/tree/main/guacamole-common-js)
