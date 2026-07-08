# 🌮 Tortilla

> *The ultimate learning shell, paired perfectly with Guacamole.*

A browser-based lab environment for interactive training and exercises, featuring SSH access powered by Apache Guacamole and a customizable React frontend.

> **For AI Agents**: See [AGENTS.md](./AGENTS.md) for a technical overview optimized for AI assistance.

## Project Overview

This project provides an interactive lab environment where users can:
- Access SSH terminals directly in the browser (no local SSH client needed)
- Follow structured lab exercises with step-by-step instructions
- Validate task completion with automated checks
- Track progress through multiple lab modules

### Key Features

- **Browser-based SSH**: Apache Guacamole provides secure terminal access via WebSocket
- **Custom React Frontend**: Split-pane interface with lab instructions and terminal side-by-side
- **Customizable Branding**: Colors, logos, and fonts are fully configurable via environment variables
- **Collapsible Module Sidebar**: Slide-out panel for navigating between lab modules
- **Light/Dark Mode**: Toggle between themes (sun/moon icon) with localStorage persistence
- **Session Persistence**: Stay logged in across page refreshes (1-hour token expiry)
- **Progress Tracking**: Lab progress and task validations persist across sessions
- **Lab Exercises with Validation**: Tasks include automated SSH validation commands
- **Right-click Copy/Paste**: Context menu support in the terminal for clipboard operations
- **Resizable Split View**: Adjustable layout with double-click to reset to 50/50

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
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │                    React Frontend (:3000)                           │    │
│  │  ┌─────────────────────┐    ┌─────────────────────────────────┐     │    │
│  │  │     Lab Panel       │    │         Terminal                │     │    │
│  │  │  - Instructions     │    │   (Guacamole Client)            │     │    │
│  │  │  - Task Navigation  │    │   - SSH via WebSocket           │     │    │
│  │  │  - Validation       │    │   - Right-click menu            │     │    │
│  │  └─────────────────────┘    └─────────────────────────────────┘     │    │
│  └─────────────────────────────────────────────────────────────────────┘    │
└───────────────────────────────────┬─────────────────────────────────────────┘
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
│  - Permissions       │  ┌─────────────────────────────────────────┐
└──────────────────────┘  │           test-ssh (:22)                │
                          │   - Alpine Linux                        │
                          │   - User: student / student             │
                          │   - Lab practice environment            │
                          └─────────────────────────────────────────┘
```

### Docker Services

| Service     | Image/Build             | Port  | Purpose                                      |
|-------------|-------------------------|-------|----------------------------------------------|
| `postgres`  | postgres:15-alpine      | 5432  | Guacamole database (users, connections)      |
| `guacd`     | guacamole/guacd         | 4822  | Guacamole protocol daemon (SSH/RDP proxy)    |
| `guacamole` | guacamole/guacamole     | 8080  | Web application (REST API, WebSocket tunnel) |
| `test-ssh`  | targets/container/      | 22    | Target SSH server for lab exercises          |
| `frontend`  | frontend/Dockerfile     | 3000  | React application with Vite                  |

> **Note:** By default, Tortilla connects to a container-based SSH target (`test-ssh`). For multi-node environments (e.g., Kubernetes labs), see [targets/README.md](targets/README.md) for VM setup instructions.

---

## Quick Start

### Prerequisites

- Docker Desktop or Docker Engine with Docker Compose
- macOS, Linux, or Windows with WSL2

### Using the Run Script (Recommended)

```bash
# Clone and start
git clone <repo>
cd tortilla
./run.sh up          # Start with container target
# OR
./run.sh vm-up       # Start with VM targets (requires VirtualBox)
```

On Windows:
```powershell
.\run.ps1 up         # Start with container target
# OR
.\run.ps1 vm-up      # Start with VM targets (requires VirtualBox)
```

Run `./run.sh help` (or `.\run.ps1 help` on Windows) to see all available commands.

### Setup Steps

1. **Start all services:**
   ```bash
   docker compose up -d
   ```

2. **Access the application:**
   - **Frontend**: http://localhost:3000
   - **Guacamole Admin**: http://localhost:8080/guacamole
   - **Login**: `guacadmin` / `guacadmin`

3. **(Optional) Customize** - Edit `docker-compose.yml` to change branding, colors, or load custom labs. See [Configuration](#configuration) below.

### Stopping the Environment

```bash
docker compose down
```

To also remove volumes (database data):
```bash
docker compose down -v
```

---

## Project Structure

```
tortilla/
├── docker-compose.yml      # Docker services and configuration
├── targets/
│   ├── container/          # Container SSH target
│   │   └── Dockerfile
│   └── vm/                 # VM SSH targets
│       ├── config.sh
│       ├── scripts/
│       └── ...
├── guacamole/
│   └── initdb.sql          # Guacamole PostgreSQL init
├── README.md               # This file
│
└── frontend/
    ├── Dockerfile          # Node.js container for React app
    ├── package.json        # Dependencies and scripts
    ├── vite.config.ts      # Vite config with proxy and validation API
    ├── index.html          # Entry HTML
    ├── tsconfig.json       # TypeScript configuration
    │
    ├── public/
    │   ├── fonts/          # Custom brand fonts (woff2)
    │   └── images/         # Custom logos (SVG)
    │
    └── src/
        ├── main.tsx        # React entry point
        ├── App.tsx         # Main application component
        ├── App.css         # Application styles
        │
        ├── components/
        │   ├── Terminal.tsx          # Guacamole terminal with copy/paste
        │   ├── LabPanel.tsx          # Lab instructions and navigation
        │   ├── LabPanel.css
        │   ├── SplitPane.tsx         # Resizable split layout
        │   ├── SplitPane.css
        │   ├── Sidebar.tsx           # Collapsible module sidebar
        │   ├── Sidebar.css
        │   ├── Login.tsx             # Authentication form
        │   ├── ConnectionStatus.tsx  # Connection indicator
        │   ├── ConnectionStatus.css
        │   ├── ErrorBoundary.tsx     # React error boundary
        │   ├── ErrorBoundary.css
        │   ├── LoadingScreen.tsx     # Loading indicator
        │   ├── LoadingScreen.css
        │   ├── Toast.tsx             # Notification toasts
        │   └── Toast.css
        │
        ├── content/
        │   └── labs.ts               # Lab definitions (tasks, validation)
        │
        ├── services/
        │   └── guacamole.ts          # Guacamole API client
        │
        ├── styles/
        │   └── theme.css             # Brand theme variables
        │
        └── types/
            └── guacamole-common-js.d.ts  # TypeScript declarations
```

---

## Frontend Components

### Terminal.tsx
The Guacamole terminal component wraps the `guacamole-common-js` library:
- **WebSocket Connection**: Connects to Guacamole's WebSocket tunnel
- **Keyboard/Mouse Handling**: Captures input and sends to remote server
- **Right-click Context Menu**: Copy and Paste operations via clipboard API
- **Auto-resize**: Debounced resize handling (100ms) for smooth split-pane adjustments

### LabPanel.tsx
The lab instructions panel with interactive features:
- **Task Navigation**: Numbered dots showing progress (active/passed/failed states)
- **Markdown Rendering**: Instructions rendered with react-markdown and remark-gfm
- **Progressive Hints**: Click to reveal hints one at a time
- **Validation Button**: Triggers task validation with visual feedback

### SplitPane.tsx
A resizable split-pane layout:
- **Draggable Divider**: Resize panels by dragging
- **Double-click Reset**: Returns to 50/50 split
- **Minimum Widths**: Prevents panels from becoming too small (250px left, 400px right)

### Sidebar.tsx
Collapsible module navigation sidebar:
- **Slide-in Panel**: Opens from the left, pushes main content
- **Module List**: Shows all available labs with task count and estimated time
- **Active Indicator**: Orange accent bar highlights current module
- **Toggle Button**: Hamburger menu (☰) in header to open/close

### App.tsx
Main application orchestrating all components:
- **Authentication State**: Login flow via Guacamole API
- **Lab State**: Current lab, task index, validation results
- **Theme State**: Light/dark mode with localStorage persistence
- **Sidebar State**: Open/closed state for module navigation
- **Header**: Logo, module name, theme toggle, connection status, logout
- **Footer**: Lab info, estimated time, task progress

---

## Lab Content

Labs are defined in `frontend/src/content/labs.ts` as TypeScript objects.

### Lab Structure

```typescript
interface Lab {
  id: string;                    // Unique identifier (e.g., 'linux-basics')
  title: string;                 // Display name
  description: string;           // Brief description
  estimatedMinutes: number;      // Expected completion time
  useRealValidation?: boolean;   // If true, runs SSH commands; if false, mock
  tasks: LabTask[];              // Array of tasks
}

interface LabTask {
  id: string;                    // Unique task ID
  title: string;                 // Task heading
  instructions: string;          // Markdown content with steps
  hints: string[];               // Progressive hints
  validation?: {
    command: string;             // Shell command to run
    expectedOutput?: string;     // Expected output to match
  };
}
```

### Validation Modes

**Real Validation** (`useRealValidation: true`):
- Runs the validation command via SSH on the test-ssh container
- Compares output against `expectedOutput` (exact match after trimming)
- If no `expectedOutput`, checks for exit code 0

**Mock Validation** (`useRealValidation: false`):
- Simulates validation with 70% pass rate (for demos)
- 1.5-second delay to simulate checking

### Validation API Endpoint

The validation API is implemented as Vite middleware in `vite.config.ts`:

```
POST /api/validate
Content-Type: application/json

{
  "command": "test -d ~/lab-work && echo PASS || echo FAIL"
}

Response:
{
  "success": true,
  "output": "PASS",
  "exitCode": 0
}
```

The API connects to the `test-ssh` container via SSH (using the ssh2 library) and executes the command as the `student` user.

### Adding New Labs

1. Edit `frontend/src/content/labs.ts`
2. Add a new lab object to the `labs` array
3. Include tasks with instructions (Markdown supported) and validation commands
4. Set `useRealValidation: true` to enable SSH-based validation

---

## Lab Packs

Lab packs are YAML files that define collections of lab exercises. They allow you to share, version, and switch between different training curricula without modifying code.

### Using a Lab Pack

**Option 1: Mount the labs directory** (recommended for development)

Add a volume mount to make lab packs available:

```yaml
frontend:
  environment:
    VITE_LABS_URL: "/labs/examples/template/labs.yaml"
  volumes:
    - ./frontend:/app
    - frontend_node_modules:/app/node_modules
    - ./labs:/app/public/labs:ro  # Add this line
```

**Option 2: External URL** (for production/sharing)

```yaml
frontend:
  environment:
    VITE_LABS_URL: "https://example.com/my-labs.yaml"
```

**Option 3: Built-in labs** (default)

```yaml
frontend:
  environment:
    VITE_LABS_URL: ""  # Empty = uses default Getting Started labs
```

After changing configuration: `docker compose up -d --force-recreate frontend`

### Available Lab Packs

| Pack | Path | Description |
|------|------|-------------|
| Template | `labs/examples/template/` | Starter template for new packs |

### Creating Custom Lab Packs

See [labs/README.md](./labs/README.md) for the complete lab pack schema, validation patterns, and best practices.

---

## Branding Configuration

The application supports full branding customization via environment variables in `docker-compose.yml`.

### Default Theme

Out of the box, the application uses an open-source friendly teal/cyan color scheme (`#0891B2`) with system fonts. No configuration required—just run `docker compose up -d`.

### Environment Variables

Edit the `frontend` service in `docker-compose.yml` to customize branding:

```yaml
frontend:
  environment:
    # App Identity
    VITE_APP_NAME: "My Lab Environment"
    VITE_ORG_NAME: "My Organization"

    # Primary Colors (hex values)
    VITE_PRIMARY_COLOR: "#FF6200"
    VITE_PRIMARY_COLOR_HOVER: "#E55800"

    # Semantic Colors
    VITE_SUCCESS_COLOR: "#65FF39"
    VITE_WARNING_COLOR: "#FFE100"
    VITE_ERROR_COLOR: "#CE2323"
    VITE_INFO_COLOR: "#89D6FD"

    # Logos (relative to public folder or absolute URLs)
    VITE_LOGO_URL: "/images/logo.svg"
    VITE_LOGO_WHITE_URL: "/images/logo-white.svg"
    VITE_SHOW_ORG_LOGO: "true"

    # Typography (font name only - fallbacks added automatically)
    VITE_FONT_DISPLAY: "Inter"
    VITE_FONT_BODY: "Inter"
```

### Custom Logos

1. Place your logo files in `public/images/`
2. Mount the directory: `./public/images:/app/public/images:ro`
3. Set `VITE_LOGO_URL` and `VITE_LOGO_WHITE_URL`

### Custom Fonts & Theme Overrides

1. Create `public/styles/custom.css` for fonts and/or theme overrides:
   ```css
   /* Custom fonts */
   @font-face {
     font-family: 'My Brand Font';
     src: url('/fonts/my-font.woff2') format('woff2');
     font-weight: 400;
     font-display: swap;
   }

   /* Theme overrides (optional) */
   :root {
     --color-bg-primary: #1a1a2e;
   }
   ```
2. Place font files in `public/fonts/` (if using custom fonts)
3. Mount directories and set environment variables:
   ```yaml
   environment:
     VITE_FONT_DISPLAY: "My Brand Font"
     VITE_CUSTOM_CSS: "/styles/custom.css"
   volumes:
     - ./public/fonts:/app/public/fonts:ro
     - ./public/styles:/app/public/styles:ro
   ```

See `frontend/src/styles/theme.css` for all available CSS variables.

### Branding Architecture

The branding system is implemented in `frontend/src/config/branding.ts`:
- Loads configuration from `import.meta.env` (Vite environment variables)
- Provides TypeScript-typed `BrandingConfig` interface
- `applyBrandingStyles()` injects CSS custom properties at runtime
- Falls back to system fonts if no custom fonts are specified

---

## Styling & Theming

### Light/Dark Mode

The application supports both light and dark themes:

- **Toggle**: Click the sun/moon icon in the header to switch modes
- **Persistence**: Theme preference is saved to localStorage
- **Terminal**: The terminal display automatically inverts colors in light mode using CSS filters
- **Default**: Dark mode (optimized for terminal work)

**Dark Mode (default):**
- Dark backgrounds (`#0D0804`, `#111010`)
- Light text (`#F7F4F1`)
- Bright green for success indicators

**Light Mode:**
- Light backgrounds (`#FFFFFF`, `#F7F4F1`)
- Dark text (`#0D0804`)
- Dark green (`#1E8700`) for success indicators (better contrast)

### CSS Variables

All theme values are defined in `frontend/src/styles/theme.css`:

```css
:root {
  /* Brand Colors (set via branding.ts) */
  --color-accent: #FF6200;
  --color-secondary: #7724FF;
  
  /* Backgrounds (Dark Terminal Theme) */
  --color-bg-primary: #0D0804;
  --color-bg-secondary: #111010;
  
  /* Validation States */
  --color-success: #65FF39;
  --color-error: #CE2323;
  
  /* Typography (set via branding.ts) */
  --font-display: system-ui, sans-serif;
  --font-body: system-ui, sans-serif;
}

/* Light mode overrides */
[data-theme="light"] {
  --color-bg-primary: #FFFFFF;
  --color-bg-secondary: #F7F4F1;
  --color-text-primary: #0D0804;
}
```

### Typography

By default, the application uses system fonts for broad compatibility:
- **System UI fonts** for headlines and body text
- **JetBrains Mono / Fira Code** for monospace (terminal)

Custom fonts can be added via `VITE_FONT_*` environment variables.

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
    
    # Colors
    VITE_PRIMARY_COLOR: "#FF6200"
    
    # Logos
    VITE_LOGO_URL: "/images/my-logo.svg"
```

### Available Settings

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
| `VITE_CUSTOM_CSS` | URL to custom CSS (for @font-face) | (none) |

After changing configuration, restart the frontend:
```bash
docker compose up -d --force-recreate frontend
```

### Database Initialization (guacamole/initdb.sql)

The `guacamole/initdb.sql` file contains the complete Guacamole PostgreSQL schema:
- User and permission tables
- Connection configuration storage
- Session management tables

This file is generated by Guacamole and mounted into the PostgreSQL container at startup.

### Vite Configuration (vite.config.ts)

Key configurations:
- **Proxy**: Routes `/guacamole/*` to the Guacamole container (port 8080)
- **WebSocket**: Enables WebSocket proxying for the terminal connection
- **Validation API**: Custom middleware at `/api/validate` for task validation

---

## Development

### ⚠️ Containerized Development

**It is highly encouraged that all development be done using containers.** Avoid running `npm install` or `npm` commands directly on your host machine.

```bash
# Start development environment
docker compose up -d

# Apply environment variable changes
docker compose up -d --force-recreate frontend

# View logs
docker compose logs -f frontend
```

**Why containerized?**
- Consistent environment across machines
- No local Node.js/npm required
- Dependencies stay in Docker volumes (not polluting host)
- Matches production setup

### Prerequisites

- Docker (includes Docker Compose)
- That's it! No Node.js installation needed.

### Modifying Code

1. Edit files in `frontend/src/` - Vite hot-reloads automatically
2. For environment variable changes: `docker compose up -d --force-recreate frontend`

### Running Tests

Tests use [Vitest](https://vitest.dev/) with React Testing Library. Use `docker-compose.test.yml` for testing:

```bash
# Run tests once
docker compose -f docker-compose.test.yml run --rm frontend npm run test:run

# Run tests in watch mode (re-runs on file changes)
docker compose -f docker-compose.test.yml run --rm frontend npm test

# Run specific test file
docker compose -f docker-compose.test.yml run --rm frontend npx vitest run tests/components/Login.test.tsx
```

Test files are in the `frontend/tests/` directory, mirroring the `src/` structure:
```
frontend/tests/
├── components/    # Component tests
├── config/        # Config tests
├── content/       # Content loader tests
├── services/      # Service tests
└── setup.ts       # Test setup
```

> **Note:** Tests are excluded from production images via `.dockerignore`.

### Creating Lab Packs

See [labs/README.md](./labs/README.md) for creating custom lab content.

### Adding Validation Commands

Validation commands run on the `test-ssh` container as user `student`. Ensure:
- Commands are POSIX-compatible (Alpine Linux)
- Use absolute paths or `~` for home directory
- Return clear PASS/FAIL output for reliable matching

Example:
```json
{
  "command": "test -f ~/expected-file.txt && echo PASS || echo FAIL",
  "expectedOutput": "PASS"
}
```

### Restarting Services

```bash
# Restart frontend (for environment variable changes)
docker compose up -d --force-recreate frontend

# Restart all services
docker compose up -d --force-recreate
```

### Viewing Logs

```bash
# All services
docker compose logs -f

# Specific service
docker compose logs -f frontend
docker compose logs -f guacamole
```

---

## Development

### Hot Reload for Frontend Development

By default, the frontend is built and served as a static production bundle. For active development with hot reload, mount the source directory:

```yaml
# docker-compose.override.yml (create this file)
services:
  frontend:
    volumes:
      - ./frontend:/app
      - ./labs:/app/public/labs:ro
      - frontend_node_modules:/app/node_modules
    command: ["sh", "-c", "npm install && npm run dev -- --host"]

volumes:
  frontend_node_modules:
```

Then run:
```bash
docker compose up -d frontend
```

Changes to files in `frontend/src/` will automatically trigger a browser refresh.

---

## Troubleshooting

### Guacamole Connection Issues

1. Ensure all services are running: `docker compose ps`
2. Check Guacamole logs: `docker compose logs guacamole`
3. The SSH connection is auto-created via `guacamole/initdb.sql`. If missing, reset the database:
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

