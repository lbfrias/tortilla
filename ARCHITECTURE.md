# Tortilla Architecture

> Technical architecture documentation for the Tortilla learning platform.

## System Overview

Tortilla is a browser-based training lab platform that combines interactive terminal access with guided exercises. It uses Apache Guacamole for remote desktop/SSH access and React for the user interface.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                                  Browser                                    │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                         React Frontend (:3000)                        │  │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────────────┐ │  │
│  │  │   Sidebar    │  │   LabPanel   │  │        Terminal              │ │  │
│  │  │  (modules)   │  │ (instructions│  │  (Guacamole WebSocket)       │ │  │
│  │  │              │  │  + validate) │  │                              │ │  │
│  │  └──────────────┘  └──────────────┘  └──────────────────────────────┘ │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
         │                        │                         │
         │                        │                         │
         ▼                        ▼                         ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                            Docker Services                                   │
│                                                                              │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌──────────────┐   │
│  │  frontend   │───►│  guacamole  │───►│    guacd    │───►│   test-ssh   │   │
│  │   (Vite)    │    │   (:8080)   │    │   (:4822)   │    │    (:22)     │   │
│  │   :3000     │    │             │    │  (daemon)   │    │  (target)    │   │
│  └─────────────┘    └──────┬──────┘    └─────────────┘    └──────────────┘   │
│         │                  │                                                 │
│         │                  ▼                                                 │
│         │           ┌─────────────┐                                          │
│         │           │  postgres   │                                          │
│         │           │   (:5432)   │                                          │
│         │           │ (users/conn)│                                          │
│         │           └─────────────┘                                          │
│         │                                                                    │
│         └───────────────────── /api/validate ───────────────────────────────►│
│                              (SSH via ssh2)                      test-ssh    │
└──────────────────────────────────────────────────────────────────────────────┘
```

## Services

### postgres

PostgreSQL database for Guacamole's authentication and connection data.

| Aspect | Details |
|--------|---------|
| **Image** | `postgres:15.18-alpine` |
| **Port** | 5432 (internal only) |
| **Database** | `guacamole_db` |
| **Schema** | Initialized via `guacamole/initdb.sql` |
| **Data** | Users, connections, permissions |
| **Volume** | `postgres_data` (persistent) |

### guacd

The Guacamole daemon - a protocol proxy that handles actual connections to remote systems.

| Aspect | Details |
|--------|---------|
| **Image** | `guacamole/guacd:1.5.5` |
| **Port** | 4822 (internal only) |
| **Protocols** | SSH, RDP, VNC, Telnet |
| **Function** | Translates Guacamole protocol to native protocols |
| **Platform** | `linux/amd64` (required for ARM Macs) |

### guacamole

The Guacamole web application - REST API and WebSocket tunnel.

| Aspect | Details |
|--------|---------|
| **Image** | `guacamole/guacamole:1.5.5` |
| **Port** | 8080 |
| **Function** | Authentication, connection management, WebSocket tunnel |
| **Dependencies** | postgres (auth), guacd (connections) |
| **Auth method** | Username/password stored in PostgreSQL |

### frontend

React application with Vite dev server.

| Aspect | Details |
|--------|---------|
| **Build** | `frontend/Dockerfile` (multi-stage) |
| **Port** | 3000 |
| **Stack** | React 18 + TypeScript + Vite |
| **Proxy** | `/guacamole/*` → guacamole:8080 |
| **API** | `/api/validate` (Vite middleware) |
| **Hot Reload** | Source mounted as volume |

### test-ssh

SSH target container for lab exercises.

| Aspect | Details |
|--------|---------|
| **Build** | `targets/container/Dockerfile` |
| **Image** | Alpine Linux 3.21 |
| **Port** | 22 (SSH) |
| **User** | `student/student` (configurable) |
| **Tools** | bash, curl, vim, jq, htop, fastfetch |

---

## Data Flows

### Authentication Flow

```
┌────────────┐    ┌─────────────┐    ┌────────────┐    ┌──────────┐
│   Browser  │    │   Frontend  │    │  Guacamole │    │ Postgres │
│ (Login.tsx)│    │ (Vite:3000) │    │   (:8080)  │    │ (:5432)  │
└─────┬──────┘    └──────┬──────┘    └─────┬──────┘    └────┬─────┘
      │                  │                 │                │
      │ POST credentials │                 │                │
      ├─────────────────►│                 │                │
      │                  │                 │                │
      │                  │ POST /guacamole/api/tokens       │
      │                  ├────────────────►│                │
      │                  │                 │                │
      │                  │                 │ Query users    │
      │                  │                 ├───────────────►│
      │                  │                 │                │
      │                  │                 │ User data      │
      │                  │                 │◄───────────────┤
      │                  │                 │                │
      │                  │ { authToken }   │                │
      │                  │◄────────────────┤                │
      │                  │                 │                │
      │ Token + save to  │                 │                │
      │ localStorage     │                 │                │
      │◄─────────────────┤                 │                │
      │                  │                 │                │
```

**Session Management:**
- Token stored in `localStorage` as `guacamole_session`
- Session expires after 1 hour (`SESSION_MAX_AGE_MS`)
- `restoreSession()` validates token on page load

### Terminal Connection Flow

```
┌────────────┐    ┌─────────────┐    ┌────────────┐    ┌────────┐    ┌──────────┐
│   Browser  │    │   Frontend  │    │  Guacamole │    │ guacd  │    │ test-ssh │
│(Terminal)  │    │ (Vite:3000) │    │   (:8080)  │    │(:4822) │    │  (:22)   │
└─────┬──────┘    └──────┬──────┘    └─────┬──────┘    └───┬────┘    └────┬─────┘
      │                  │                 │               │              │
      │ WebSocket connect│                 │               │              │
      │ /guacamole/websocket-tunnel        │               │              │
      ├─────────────────►├────────────────►│               │              │
      │                  │                 │               │              │
      │                  │                 │ TCP connect   │              │
      │                  │                 ├──────────────►│              │
      │                  │                 │               │              │
      │                  │                 │               │ SSH connect  │
      │                  │                 │               ├─────────────►│
      │                  │                 │               │              │
      │◄═════════════════╪═════════════════╪═══════════════╪══════════════╡
      │         Bidirectional Guacamole Protocol Stream                   │
      │═════════════════►╪═════════════════╪═══════════════╪═════════════►│
      │                  │                 │               │              │
      │ Keyboard/mouse   │                 │               │ SSH input    │
      ├─────────────────►│────────────────►│──────────────►│─────────────►│
      │                  │                 │               │              │
      │ Display updates  │                 │               │ SSH output   │
      │◄─────────────────│◄────────────────│◄──────────────│◄─────────────│
      │                  │                 │               │              │
```

**Protocol Translation:**
1. Browser sends Guacamole protocol over WebSocket
2. guacamole server tunnels to guacd daemon
3. guacd translates to SSH protocol
4. SSH session established with target

### Validation Flow

```
┌────────────┐    ┌─────────────────────────────┐    ┌──────────┐
│   Browser  │    │         Frontend            │    │ test-ssh │
│(LabPanel)  │    │  (Vite + validation API)    │    │  (:22)   │
└─────┬──────┘    └──────────────┬──────────────┘    └────┬─────┘
      │                          │                        │
      │ Click "Validate"         │                        │
      ├─────────────────────────►│                        │
      │                          │                        │
      │ POST /api/validate       │                        │
      │ { command: "..." }       │                        │
      ├─────────────────────────►│                        │
      │                          │                        │
      │                          │ SSH connect (ssh2)     │
      │                          ├───────────────────────►│
      │                          │                        │
      │                          │ Execute command        │
      │                          ├───────────────────────►│
      │                          │                        │
      │                          │ stdout/stderr + exit   │
      │                          │◄───────────────────────┤
      │                          │                        │
      │ { success, output,       │                        │
      │   exitCode }             │                        │
      │◄─────────────────────────┤                        │
      │                          │                        │
      │ Compare with             │                        │
      │ expectedOutput           │                        │
      │ Update UI state          │                        │
      │                          │                        │
```

**Validation Types:**
- **Real validation** (`useRealValidation: true`): SSH command execution
- **Mock validation** (`useRealValidation: false`): 70% pass rate, 1.5s delay

---

## Frontend Architecture

### Component Tree

```
App.tsx
├── Login.tsx                    # Authentication form
├── Sidebar.tsx                  # Module navigation drawer
│   └── Lab list (clickable)
├── Header                       # Brand logo, theme toggle, logout
├── SplitPane.tsx               # Resizable left/right panels
│   ├── LabPanel.tsx (left)     # Instructions + validation
│   │   ├── Task dots           # Progress indicator
│   │   ├── Markdown content    # Task instructions
│   │   ├── Hints (collapsible) # Help for stuck users
│   │   └── Validate button     # Trigger validation
│   └── Terminal.tsx (right)    # Guacamole client
│       └── Display element     # Canvas for terminal output
└── Footer                       # Lab title, time, task count
```

### State Management

All state is managed in `App.tsx` using React hooks:

```typescript
// Authentication State
authenticated: boolean           // Login status
token: string | null            // Guacamole auth token
connections: Connection[]       // Available SSH connections
selectedConnection: string      // Current connection ID

// UI State
sidebarOpen: boolean            // Module drawer visibility
theme: 'dark' | 'light'         // Color theme (persisted)
loading: boolean                // Auth/restore in progress

// Lab State
labs: Lab[]                     // All available labs
currentLab: Lab                 // Active lab
currentTaskIndex: number        // Current task (0-based)
validationState: ValidationState // 'idle'|'validating'|'passed'|'failed'
taskValidations: TaskValidationMap // Per-task results
```

### Persistence

| Data | Storage Key | Expiry |
|------|-------------|--------|
| Auth session | `guacamole_session` | 1 hour |
| Lab progress | `lab_progress` | Never |
| Theme | `theme` | Never |

### Key Files

```
frontend/src/
├── App.tsx                 # Root component, state management
├── App.css                 # Global layout styles
├── main.tsx                # React entry point
├── constants.ts            # Configuration constants
├── components/
│   ├── Terminal.tsx        # Guacamole WebSocket client
│   ├── LabPanel.tsx        # Lab instructions + validation
│   ├── SplitPane.tsx       # Resizable panels
│   ├── Sidebar.tsx         # Module navigation
│   ├── Login.tsx           # Authentication form
│   └── LoadingSkeleton.tsx # Loading states
├── services/
│   └── guacamole.ts        # Guacamole REST API wrapper
├── content/
│   └── labs.ts             # Lab loader (YAML/JSON)
├── config/
│   └── branding.ts         # Branding configuration
└── styles/
    └── theme.css           # CSS variables, theming
```

---

## Target Modes

Tortilla supports two SSH target modes:

### Container Mode (Default)

Single Alpine Linux container for individual exercises.

```
┌─────────────────────────────────────────────┐
│             Docker Network                  │
│                                             │
│  ┌─────────┐         ┌─────────────────┐    │
│  │  guacd  │────────►│    test-ssh     │    │
│  │         │   SSH   │  (Alpine:3.21)  │    │
│  └─────────┘         │                 │    │
│                      │  student:student│    │
│                      └─────────────────┘    │
└─────────────────────────────────────────────┘
```

**Start command:** `./run.sh up`

**Characteristics:**
- Fast startup (~5 seconds)
- Minimal resources (~50MB RAM)
- Single-node only
- Ephemeral (reset on restart)

### VM Mode

Multiple VirtualBox VMs for multi-node labs (e.g., Kubernetes).

```
┌─────────────────────────────────────────────────────────────────┐
│                      Host Machine                               │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │                  Docker Network                         │    │
│  │  ┌─────────┐                                            │    │
│  │  │  guacd  │──┐                                         │    │
│  │  └─────────┘  │                                         │    │
│  └───────────────┼─────────────────────────────────────────┘    │
│                  │                                              │
│    Port Forward  │  localhost:2210 ──► VM 1:22                  │
│                  │  localhost:2211 ──► VM 2:22                  │
│                  │  localhost:2212 ──► VM 3:22                  │
│                  ▼                                              │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                    VirtualBox                            │   │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐       │   │
│  │  │  Node 1     │  │  Node 2     │  │  Node 3     │       │   │
│  │  │ (Debian 13) │  │ (Debian 13) │  │ (Debian 13) │       │   │
│  │  │             │  │             │  │             │       │   │
│  │  │ NAT:2210    │  │ NAT:2211    │  │ NAT:2212    │       │   │
│  │  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘       │   │
│  │         │                │                │              │   │
│  │         └────────────────┼────────────────┘              │   │
│  │                          │                               │   │
│  │              Internal Network (192.168.100.x)            │   │
│  │              VM-to-VM Communication                      │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

**Start command:** `./run.sh vm-up`

**Characteristics:**
- Slower startup (~2-5 minutes)
- Higher resources (2 CPU, 2GB RAM per VM)
- Multi-node capable
- Persistent across restarts
- Full Debian environment

**VM Configuration** (`targets/vm/config.sh`):

| Variable | Default | Description |
|----------|---------|-------------|
| `VM_COUNT` | 3 | Number of VMs |
| `VM_CPUS` | 2 | CPUs per VM |
| `VM_MEMORY_MB` | 2048 | Memory per VM |
| `VM_DISK_SIZE_MB` | 10240 | Disk size (10GB) |
| `VM_SSH_PORT_START` | 2210 | Host SSH port base |
| `VM_INTERNAL_IP_PREFIX` | 192.168.100 | Internal network |

---

## Branding System

### Overview

Tortilla supports full white-labeling via environment variables and the `branding/` directory.

```
┌─────────────────────────────────────────────────────────────┐
│                    Branding Pipeline                        │
│                                                             │
│  ┌──────────────────┐    ┌──────────────────┐               │
│  │  Environment     │    │  branding.ts     │               │
│  │  Variables       │───►│  loadConfig()    │               │
│  │  (VITE_*)        │    └────────┬─────────┘               │
│  └──────────────────┘             │                         │
│                                   ▼                         │
│                       ┌──────────────────────┐              │
│                       │  applyBrandingStyles │              │
│                       │  (CSS Variables)     │              │
│                       └──────────┬───────────┘              │
│                                  │                          │
│                                  ▼                          │
│  ┌──────────────────────────────────────────────────────┐   │
│  │                  Document Root                       │   │
│  │  --color-brand-primary: #FF6200                    │   │
│  │  --color-accent: #FF6200                           │   │
│  │  --font-display: "Custom Font", sans-serif           │   │
│  │  --font-mono: "JetBrains Mono", monospace            │   │
│  └──────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `VITE_APP_NAME` | "Tortilla" | Application title |
| `VITE_ORG_NAME` | "" | Organization name |
| `VITE_PRIMARY_COLOR` | "#0891B2" | Brand color (header, buttons) |
| `VITE_SECONDARY_COLOR` | "#8B5CF6" | Secondary accent |
| `VITE_LOGO_URL` | "" | Logo image path |
| `VITE_LOGO_WHITE_URL` | "" | White logo for header |
| `VITE_FONT_DISPLAY` | System fonts | Display/heading font |
| `VITE_FONT_BODY` | System fonts | Body text font |
| `VITE_FONT_MONO` | JetBrains Mono | Terminal/code font |
| `VITE_LABS_URL` | "" | External lab pack URL |

### Branding Directory Structure

For organization forks, use the `branding/` directory:

```
branding/<name>/
├── config.env              # Environment variable overrides
├── docker-compose.yml      # Extends base compose
├── logo.txt                # ASCII art for terminal
└── public/                 # Static assets
    ├── images/
    │   ├── logo.svg
    │   └── logo-white.svg
    └── fonts/              # Custom web fonts
        └── custom-font.woff2
```

**Deployment:**

```bash
# List available brands
./run.sh brand-list

# Run with branding
./run.sh up --brand examples/sample

# VM mode with branding
./run.sh vm-up --brand mycompany
```

---

## Lab Content System

### Lab Loading Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                     Lab Loading Pipeline                        │
│                                                                 │
│  ┌─────────────────┐                                            │
│  │ VITE_LABS_URL   │                                            │
│  │ (env variable)  │                                            │
│  └────────┬────────┘                                            │
│           │                                                     │
│           ▼                                                     │
│  ┌─────────────────┐    ┌─────────────────┐                     │
│  │ URL provided?   │───►│ fetch(url)      │                     │
│  │                 │YES │                 │                     │
│  └────────┬────────┘    └────────┬────────┘                     │
│           │NO                    │                              │
│           ▼                      ▼                              │
│  ┌─────────────────┐    ┌─────────────────┐                     │
│  │ Use defaultLabs │    │ Parse YAML/JSON │                     │
│  │ (built-in)      │    │                 │                     │
│  └────────┬────────┘    └────────┬────────┘                     │
│           │                      │                              │
│           │                      ▼                              │
│           │             ┌─────────────────┐                     │
│           │             │ Validate schema │                     │
│           │             │ (id, title,     │                     │
│           │             │  tasks[])       │                     │
│           │             └────────┬────────┘                     │
│           │                      │                              │
│           └──────────────────────┼─────────────────────────────►│
│                                  │                              │
│                                  ▼                              │
│                         ┌─────────────────┐                     │
│                         │ setLabs(labs)   │                     │
│                         │ App State       │                     │
│                         └─────────────────┘                     │
└─────────────────────────────────────────────────────────────────┘
```

### Lab Schema

```typescript
interface Lab {
  id: string;                    // Unique identifier
  title: string;                 // Display name
  description: string;           // Short description
  estimatedMinutes: number;      // Time estimate
  useRealValidation?: boolean;   // SSH validation (default: false)
  tasks: LabTask[];              // Ordered task list
}

interface LabTask {
  id: string;                    // Unique within lab
  title: string;                 // Task name
  instructions: string;          // Markdown content
  hints: string[];               // Help hints
  validation?: {
    command: string;             // Shell command to run
    expectedOutput?: string;     // Must match exactly
  };
}
```

### Lab Pack Format

Labs can be loaded from YAML or JSON:

```yaml
# labs.yaml
name: "Linux Fundamentals"
version: "1.0.0"
labs:
  - id: file-operations
    title: "File Operations"
    description: "Learn basic file management"
    estimatedMinutes: 15
    useRealValidation: true
    tasks:
      - id: create-directory
        title: "Create a Directory"
        instructions: |
          ## Create Your First Directory
          
          Use the `mkdir` command to create a directory called `projects`.
          
          ```bash
          mkdir ~/projects
          ```
        hints:
          - "The ~ symbol represents your home directory"
        validation:
          command: "test -d ~/projects && echo PASS"
          expectedOutput: "PASS"
```

### Lab Sources

| Source | Configuration | Example |
|--------|---------------|---------|
| Built-in | (none) | Default Getting Started labs |
| Public folder | `VITE_LABS_URL=/labs/pack.yaml` | `/frontend/public/labs/` |
| External URL | `VITE_LABS_URL=https://...` | Remote lab repository |

---

## Security Considerations

### Authentication
- Guacamole handles user authentication via PostgreSQL
- Tokens expire after session timeout
- No direct database access from frontend

### SSH Access
- Validation API uses dedicated SSH connection (ssh2 library)
- SSH credentials configured via environment variables
- Target container/VM isolated in Docker network

### Network Isolation
- Internal services (postgres, guacd) not exposed to host
- Only frontend (3000) and guacamole (8080) are accessible
- VM internal network isolated from host

---

## Development

### Quick Start

```bash
# Start all services (container mode)
docker compose up -d

# View logs
docker compose logs -f frontend

# Restart frontend (after env changes)
docker compose up -d --force-recreate frontend

# Run tests
docker compose -f docker-compose.test.yml run --rm frontend npm run test:run
```

### VM Mode

```bash
# Create VMs and start
./run.sh vm-up

# SSH to specific VM
./run.sh vm-ssh 1

# Check status
./run.sh vm-status

# Clean up
./run.sh vm-clean
```

### Debugging

```bash
# Check Guacamole logs
docker compose logs guacamole

# Test SSH manually
docker compose exec test-ssh sh

# Verify validation endpoint
curl -X POST http://localhost:3000/api/validate \
  -H "Content-Type: application/json" \
  -d '{"command":"echo test"}'
```
