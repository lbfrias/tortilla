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

### Screenshots

**Login Page**
![Login Page](assets/login.png "Login page")

**Sample Lab Exercise**
![Sample Lab Exercise](assets/lab.png "Sample lab exercise")

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Browser (User)                                 │
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │                    React Frontend (:3000)                           │    │
│  │  ┌─────────────────────┐    ┌─────────────────────────────────┐     │    │
│  │  │     Lab Panel       │    │         Terminal                │     │    │
│  │  │  - Instructions     │    │   (Guacamole Client)            │     │    │
│  │  │  - Task Navigation  │    │   - SSH via WebSocket           │     │    │
│  │  │  - Validation       │    │   - Right-click menu            │     │    │
│  │  └─────────────────────┘    └─────────────────────────────────┘     │    │
│  └─────────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                    ┌───────────────┼───────────────┐
                    │               │               │
                    ▼               ▼               ▼
┌──────────────────────┐  ┌─────────────────┐  ┌────────────────────┐
│   Guacamole (:8080)  │  │     guacd       │  │  Validation API    │
│   - REST API         │◄─┤   (Protocol)    │  │  (Vite Middleware) │
│   - WebSocket Tunnel │  │   - SSH proxy   │  │  - SSH to test-ssh │
│   - Authentication   │  │   - RDP proxy   │  │  - Command exec    │
└──────────┬───────────┘  └────────┬────────┘  └─────────┬──────────┘
           │                       │                     │
           ▼                       │                     │
┌──────────────────────┐           │                     │
│  PostgreSQL (:5432)  │           │                     │
│  - User accounts     │           │                     │
│  - Connections       │           ▼                     ▼
│  - Permissions       │  ┌───────────────────────────────────────────┐
└──────────────────────┘  │           test-ssh (:22)                  │
                          │   - Alpine Linux                          │
                          │   - User: configurable (default: student) │
                          │   - Lab practice environment              │
                          └───────────────────────────────────────────┘
```

> **Note:** By default, Tortilla connects to a container-based SSH target (`test-ssh`). For multi-node environments (e.g., Kubernetes labs), see [targets/README.md](targets/README.md) for VM setup.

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
| [Frontend Development](./frontend/README.md) | Components, state management, styling, validation API |
| [Lab Packs](./labs/README.md) | Creating and configuring lab exercises |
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

Example: `VM_COUNT=5 VM_MEMORY_MB=4096 ./run.sh vm-up`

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

### Guacamole Connection Issues

1. Ensure all services are running: `docker compose ps`
2. Check Guacamole logs: `docker compose logs guacamole`
3. Reset the database if SSH connection is missing:
   ```bash
   docker compose down -v
   docker compose up -d
   ```

### Validation Not Working

1. Check test-ssh is running: `docker compose exec test-ssh whoami`
2. Verify SSH connectivity: The validation API connects to `test-ssh:22`
3. Check browser console for API errors

### Frontend Not Loading

1. Check Vite is running: `docker compose logs frontend`
2. Ensure port 3000 is available
3. Try restarting: `docker compose up -d --force-recreate frontend`

---

## License

MIT License - See [LICENSE](./LICENSE) for details.

## References

- [Apache Guacamole Documentation](https://guacamole.apache.org/doc/gug/)
- [Guacamole REST API](https://guacamole.apache.org/doc/gug/guacamole-rest-api.html)
- [guacamole-common-js](https://github.com/apache/guacamole-client/tree/main/guacamole-common-js)
