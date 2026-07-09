# Tortilla Frontend

React 18 + TypeScript + Vite frontend for Tortilla — a browser-based lab environment with SSH terminal access.

> **Project Overview**: See the [main README](../README.md) for architecture, deployment, and lab authoring documentation.

---

## Table of Contents

- [Components](#components)
- [State Management](#state-management)
- [Styling & Theming](#styling--theming)
- [Branding System](#branding-system)
- [Lab System](#lab-system)
- [Development](#development)
- [Build](#build)

---

## Components

All components are located in `src/components/`.

### Terminal.tsx

Guacamole-powered SSH terminal with full keyboard/mouse support.

| Feature | Implementation |
|---------|----------------|
| **WebSocket Connection** | Connects to Guacamole tunnel at `/guacamole/websocket-tunnel` |
| **Keyboard/Mouse** | Attached to Guacamole display element; click to focus |
| **Right-click Menu** | Custom context menu for copy/paste via `navigator.clipboard` |
| **Auto-resize** | `ResizeObserver` with 100ms debounce, recalculates scale |
| **Dynamic Scaling** | Adapts to screen DPI (0.4-0.6 base scale) and container size |

**Light mode handling**: Terminal colors invert via CSS filter on the display element:
```css
[data-theme="light"] .terminal-container > div {
  filter: invert(1) hue-rotate(180deg);
}
```

### LabPanel.tsx

Lab instructions panel with task navigation and validation.

| Feature | Implementation |
|---------|----------------|
| **Task Navigation** | Numbered dots showing active/passed/failed state |
| **Markdown Rendering** | `react-markdown` + `remark-gfm` for GitHub-flavored markdown |
| **Progressive Hints** | Reveal hints one at a time on demand |
| **Validation Button** | Visual feedback: idle → validating → passed/failed |

**Validation states**:
- `idle` — Ready to validate
- `validating` — Running SSH command
- `passed` — Output matched expected
- `failed` — Output didn't match or error occurred

### SplitPane.tsx

Resizable two-panel layout with draggable divider.

| Feature | Value |
|---------|-------|
| **Default Split** | 50/50 |
| **Minimum Left Width** | 250px |
| **Minimum Right Width** | 400px |
| **Double-click Divider** | Resets to 50/50 |

### Sidebar.tsx

Slide-in navigation panel for lab modules.

| Feature | Implementation |
|---------|----------------|
| **Animation** | CSS transform slide-in, pushes main content |
| **Module List** | Shows title, task count, estimated time |
| **Active Indicator** | Highlighted background on current module |
| **z-index** | 50 (slides under header/footer at 100) |

### Login.tsx

Authentication form that calls `guacamoleService.authenticate()`.

- Username/password fields
- Error message display
- Submits to Guacamole REST API

### App.tsx

Main orchestrator component managing all application state.

**Responsibilities**:
- Authentication state (Guacamole API tokens)
- Lab state (current lab, task index, validations)
- Theme state (light/dark mode)
- Sidebar toggle
- Header with branding, theme toggle, connection status
- Footer with copyright

---

## State Management

All state lives in `App.tsx` using React hooks — no external state library.

```typescript
// Authentication
const [authenticated, setAuthenticated] = useState(false);
const [token, setToken] = useState<string | null>(null);
const [connections, setConnections] = useState<Connection[]>([]);
const [selectedConnection, setSelectedConnection] = useState<string | null>(null);

// UI
const [sidebarOpen, setSidebarOpen] = useState(false);
const [theme, setTheme] = useState<Theme>('dark');

// Lab Progress
const [currentLab, setCurrentLab] = useState<Lab>(labs[0]);
const [currentTaskIndex, setCurrentTaskIndex] = useState(0);
const [validationState, setValidationState] = useState<ValidationState>('idle');
const [taskValidations, setTaskValidations] = useState<TaskValidationMap>({});
```

### Persistence

| Data | localStorage Key | Expiry |
|------|------------------|--------|
| Auth session | `guacamole_session` | 1 hour |
| Lab progress | `lab_progress` | Never |
| Theme | `theme` | Never |

---

## Styling & Theming

### Light/Dark Mode

- **Toggle**: Sun/moon icon in header
- **Default**: Dark (optimized for terminal readability)
- **Persistence**: Saved to `localStorage` under `theme` key
- **Terminal**: Colors invert via CSS filter in light mode

### CSS Variables

Defined in `src/styles/theme.css`:

```css
:root {
  /* Brand Colors */
  --color-accent: #FF6200;
  --color-secondary: #8B5CF6;
  
  /* Dark Mode (default) */
  --color-bg-primary: #0D0804;
  --color-bg-secondary: #111010;
  --color-text-primary: #F7F4F1;
  
  /* Validation */
  --color-success: #65FF39;
  --color-success-dark: #1E8700;
  --color-error: #CE2323;
  
  /* Typography */
  --font-display: system-ui, sans-serif;
  --font-body: system-ui, sans-serif;
  --font-mono: ui-monospace, monospace;
}

[data-theme="light"] {
  --color-bg-primary: #FFFFFF;
  --color-bg-secondary: #F7F4F1;
  --color-text-primary: #0D0804;
}
```

### Key Style Files

| File | Purpose |
|------|---------|
| `src/styles/theme.css` | CSS variables, light/dark mode |
| `src/App.css` | Header, footer, layout, sidebar transitions |
| `src/components/*.css` | Component-specific styles |

---

## Branding System

Configured in `src/config/branding.ts`.

### How It Works

1. **Loads from Vite env vars** (`import.meta.env.VITE_*`)
2. **`applyBrandingStyles()`** injects CSS custom properties at runtime
3. **Falls back** to system fonts and default colors

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `VITE_APP_NAME` | `"Tortilla"` | Application name in header |
| `VITE_ORG_NAME` | `""` | Organization name in footer |
| `VITE_PRIMARY_COLOR` | `"#0891B2"` | Header background, accent color |
| `VITE_LOGO_URL` | `""` | Logo for dark backgrounds |
| `VITE_LOGO_WHITE_URL` | `""` | Logo for light backgrounds |
| `VITE_FONT_DISPLAY` | `"system-ui"` | Headings font family |
| `VITE_FONT_BODY` | `"system-ui"` | Body text font family |

### Custom Fonts

1. Add font files to `public/fonts/`
2. Declare `@font-face` in `src/styles/theme.css`
3. Set via `VITE_FONT_*` environment variables

---

## Lab System

### Lab Structure

Defined in `src/content/labs.ts`:

```typescript
interface Lab {
  id: string;
  title: string;
  description: string;
  estimatedMinutes: number;
  useRealValidation?: boolean;  // true = SSH, false = mock
  tasks: LabTask[];
}

interface LabTask {
  id: string;
  title: string;
  instructions: string;  // Markdown content
  hints: string[];
  validation?: {
    command: string;         // Shell command to execute
    expectedOutput?: string; // Must match exactly (trimmed)
  };
}
```

### Lab Loading

The `VITE_LABS_URL` environment variable controls lab content:

```bash
# Load from public folder
VITE_LABS_URL=/labs/cka/labs.yaml

# Load from external URL
VITE_LABS_URL=https://example.com/labs.yaml

# No value = use built-in Getting Started labs
```

### Validation API

Implemented as Vite middleware in `vite.config.ts`:

```
POST /api/validate
Content-Type: application/json

{ "command": "test -d ~/lab-work && echo PASS || echo FAIL" }

Response:
{ "success": true, "output": "PASS", "exitCode": 0 }
```

**How it works**:
1. Connects to `test-ssh:22` via `ssh2` package
2. Authenticates as `student` user
3. Executes validation command
4. Compares `output.trim()` against `expectedOutput`

### Validation Modes

| Mode | Behavior | Use Case |
|------|----------|----------|
| **Real** (`useRealValidation: true`) | SSH command execution, exact output match | Production labs |
| **Mock** (`useRealValidation: false`) | 70% pass rate, 1.5s delay | Demos, development |

---

## Development

### Prerequisites

- Docker and Docker Compose
- Node.js 18+ (for local tooling only)

### Running Locally

```bash
# Start all services (postgres, guacd, guacamole, test-ssh, frontend)
docker compose up -d

# Frontend available at http://localhost:3000
# Changes in src/ hot-reload automatically via Vite HMR
```

### Running Tests

```bash
# Using run.sh wrapper
./run.sh test

# Or directly with Docker Compose
docker compose -f docker-compose.test.yml run --rm frontend npm run test:run

# Watch mode (re-runs on changes)
docker compose -f docker-compose.test.yml run --rm frontend npm test

# Run specific test file
docker compose -f docker-compose.test.yml run --rm frontend npx vitest run tests/components/Login.test.tsx

# With coverage
docker compose -f docker-compose.test.yml run --rm frontend npm run test:coverage
```

### Test Structure

```
tests/
├── setup.ts           # jest-dom matchers, global test setup
├── components/        # Component tests (Login, Sidebar, etc.)
├── config/            # branding.test.ts
├── content/           # labs.test.ts
└── services/          # guacamole.test.ts
```

### Common Tasks

```bash
# Restart frontend after env var changes
docker compose up -d --force-recreate frontend

# View frontend logs
docker compose logs -f frontend

# SSH to test container for debugging
docker compose exec test-ssh sh

# Check validation manually
docker compose exec test-ssh su - student -c "test -d ~/lab-work && echo PASS"
```

---

## Build

### Development

Vite dev server with Hot Module Replacement (HMR):
- Instant updates on file save
- Preserves React state when possible
- TypeScript checking via `tsc`

### Production

Multi-stage Docker build:

```dockerfile
# Stage 1: Build
FROM node:18-alpine AS builder
COPY . .
RUN npm ci && npm run build

# Stage 2: Serve
FROM nginx:alpine
COPY --from=builder /app/dist /usr/share/nginx/html
```

**Output**: Static files in `dist/` served by nginx.

### Key Scripts

| Script | Command | Description |
|--------|---------|-------------|
| `dev` | `vite` | Start dev server with HMR |
| `build` | `vite build` | Production build to `dist/` |
| `preview` | `vite preview` | Preview production build locally |
| `test` | `vitest` | Run tests in watch mode |
| `test:run` | `vitest run` | Run tests once |
| `test:coverage` | `vitest run --coverage` | Run tests with coverage report |

---

## Dependencies

### Runtime

| Package | Purpose |
|---------|---------|
| `react` / `react-dom` | UI framework |
| `guacamole-common-js` | Guacamole client library |
| `react-markdown` | Markdown rendering |
| `remark-gfm` | GitHub-flavored markdown |
| `yaml` | Lab pack YAML parsing |

### Development

| Package | Purpose |
|---------|---------|
| `vite` | Build tool and dev server |
| `typescript` | Type checking |
| `vitest` | Test runner |
| `@testing-library/*` | React testing utilities |
| `ssh2` | SSH connection for validation API |
