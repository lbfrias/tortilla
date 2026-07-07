# Agent Guide: Tortilla

> *The ultimate learning shell, paired perfectly with Guacamole.*

This document provides AI agents with a comprehensive technical overview of the project for efficient assistance.

## ⚠️ Documentation Maintenance

**When making changes to this project, always update documentation:**

1. **README.md** - Update if changes affect:
   - Features or capabilities
   - Setup/installation steps
   - Architecture or service configuration
   - User-facing behavior

2. **AGENTS.md** (this file) - Update if changes affect:
   - File structure or key files
   - Component responsibilities
   - State management patterns
   - Technical implementation details
   - Common tasks or gotchas

Keep both documents accurate and in sync with the codebase.

## ⚠️ Development Environment

**Always use containerized environments for development and testing tasks:**
- Do NOT run local development and test in the host machine
- Use `docker compose` to run builds and tests
- Example: `docker compose up -d --build frontend` to rebuild the frontend

## ⚠️ Testing Requirements

**When modifying frontend source code (`frontend/src/`), always verify changes with tests:**

1. **Run existing tests** after making changes:
   ```bash
   docker compose -f docker-compose.test.yml run --rm frontend npm run test:run
   ```

2. **Check for related tests** before modifying a file:
   - `src/components/Login.tsx` → look for `tests/components/Login.test.tsx`
   - `src/services/guacamole.ts` → look for `tests/services/guacamole.test.ts`

3. **If no tests exist** for the modified code:
   - Ask the user: "No tests exist for [file]. Should I create tests for this change?"
   - If yes, create tests in the corresponding `tests/` subdirectory

4. **If adding new features**, write tests that cover:
   - Happy path behavior
   - Edge cases and error handling
   - User interactions (for components)

## ⚠️ Cleanup Generated Files

**After completing tasks, clean up any generated files that are not part of the project:**
- Remove temporary files (`.db`, `.tmp`, `.log`, etc.)
- Remove test artifacts not needed for the repo
- Only clean up after all pending work and user reviews are complete
- Check with `find . -name "*.db" -o -name "*.tmp" | grep -v node_modules` before committing

---

## Quick Reference

| Aspect | Details |
|--------|---------|
| **Stack** | React 18 + TypeScript + Vite, Apache Guacamole, PostgreSQL, Docker Compose |
| **Purpose** | Browser-based training lab with SSH terminal and guided exercises |
| **Entry Point** | `frontend/src/App.tsx` |
| **Lab Content** | `frontend/src/content/labs.ts` |
| **Branding Config** | `frontend/src/config/branding.ts` (env vars → CSS variables) |
| **Styling** | `frontend/src/styles/theme.css` (CSS variables) |
| **Dev Server** | `docker compose up -d` then http://localhost:3000 |
| **Rebuild Frontend** | `docker compose up -d --build frontend` |
| **Run Tests** | `docker compose -f docker-compose.test.yml run --rm frontend npm run test:run` |
| **Test Files** | `frontend/tests/` (excluded from prod image via `.dockerignore`) |

---

## Architecture Overview

```
Browser ──► React Frontend (:3000)
              ├── Lab Instructions (LabPanel)
              ├── Terminal (Guacamole Client via WebSocket)
              └── Validation API (/api/validate)
                     │
                     ▼
         ┌──────────────────────────────────────────┐
         │           Docker Services                │
         ├──────────────────────────────────────────┤
         │ guacamole (:8080) ◄─► guacd (:4822)     │
         │      │                    │              │
         │      ▼                    ▼              │
         │ postgres (:5432)    test-ssh (:22)      │
         │ (users, conns)      (student lab env)   │
         └──────────────────────────────────────────┘
```

### Key Data Flows

1. **Authentication**: `Login.tsx` → `guacamoleService.authenticate()` → Guacamole REST API → token
2. **Terminal**: `Terminal.tsx` → WebSocket → guacd → SSH → test-ssh container
3. **Validation**: `LabPanel.tsx` → `/api/validate` (Vite middleware) → SSH → test-ssh → output comparison

---

## Key Files & Responsibilities

### Frontend Core

| File | Purpose |
|------|---------|
| `App.tsx` | Root component: auth, theme, sidebar, lab state management |
| `App.css` | Global styles, header (orange), footer, sidebar-open transitions |
| `main.tsx` | React entry point |

### Components (`frontend/src/components/`)

| Component | Purpose | Key State/Props |
|-----------|---------|-----------------|
| `Terminal.tsx` | Guacamole WebSocket terminal | `connectionId`, `token`, scale=0.4, right-click menu |
| `LabPanel.tsx` | Lab instructions, task dots, validation button | `lab`, `currentTaskIndex`, `validationState`, `taskValidations` |
| `SplitPane.tsx` | Resizable left/right panels | `defaultLeftWidth=50`, min widths, double-click reset |
| `Sidebar.tsx` | Module navigation drawer | `isOpen`, `labs[]`, `currentLab`, slides in, pushes content |
| `Login.tsx` | Auth form | Calls `guacamoleService.authenticate()` |
| `Toast.tsx` | Notifications | Not actively used (validation uses button states) |
| `LoadingScreen.tsx` | Loading indicator | Displayed during auth |
| `ErrorBoundary.tsx` | React error catcher | Wraps app |
| `ConnectionStatus.tsx` | Connection indicator | Shows in header |

### Content & Services

| File | Purpose |
|------|---------|
| `content/labs.ts` | Lab definitions: tasks, instructions (Markdown), validation commands |
| `config/branding.ts` | Branding configuration (loads env vars, applies CSS variables) |
| `services/guacamole.ts` | Guacamole REST API wrapper (auth, connections) |
| `styles/theme.css` | CSS variables, light/dark mode, typography |

### Backend / Config

| File | Purpose |
|------|---------|
| `vite.config.ts` | Vite config + validation API middleware (SSH via ssh2) |
| `docker-compose.yml` | All services: postgres, guacd, guacamole, test-ssh, frontend |
| `test-ssh-target/Dockerfile` | Alpine SSH container (user: student/student) |
| `test-ssh-target/initdb.sql` | Guacamole PostgreSQL schema + default SSH connection |

---

## State Management

All state is in `App.tsx` using React hooks:

```typescript
// Auth (persisted to localStorage via guacamoleService)
const [authenticated, setAuthenticated] = useState(false);
const [token, setToken] = useState<string | null>(null);
const [connections, setConnections] = useState<Connection[]>([]);
const [selectedConnection, setSelectedConnection] = useState<string | null>(null);

// UI
const [sidebarOpen, setSidebarOpen] = useState(false);
const [theme, setTheme] = useState<Theme>('dark'); // persisted to localStorage

// Lab Progress (persisted to localStorage)
const [currentLab, setCurrentLab] = useState<Lab>(labs[0]);
const [currentTaskIndex, setCurrentTaskIndex] = useState(0);
const [validationState, setValidationState] = useState<ValidationState>('idle');
const [taskValidations, setTaskValidations] = useState<TaskValidationMap>({}); // per-task pass/fail
```

### Persistence

| Data | Storage Key | Expiry |
|------|-------------|--------|
| Auth session | `guacamole_session` | 1 hour |
| Lab progress | `lab_progress` | Never |
| Theme | `theme` | Never |

---

## Styling System

### CSS Variables (theme.css)

```css
:root {
  /* Brand colors (set dynamically by branding.ts) */
  --color-accent: #FF6200;
  --color-secondary: #7724FF;
  
  /* Dark Mode (default) */
  --color-bg-primary: #0D0804;
  --color-bg-secondary: #111010;
  --color-text-primary: #F7F4F1;
  
  /* Validation */
  --color-success: #65FF39;
  --color-success-dark: #1E8700;
  --color-error: #CE2323;
}

[data-theme="light"] {
  --color-bg-primary: #FFFFFF;
  --color-bg-secondary: #F7F4F1;
  --color-text-primary: #0D0804;
}
```

### Branding Configuration

**Default OSS theme**: Teal/cyan (`#0891B2`) with system fonts. No configuration needed.

**Custom branding**: Edit the `frontend.environment` section in `docker-compose.yml`:

```yaml
frontend:
  environment:
    VITE_APP_NAME: "My Lab"
    VITE_ORG_NAME: "My Org"
    VITE_PRIMARY_COLOR: "#FF6200"
    VITE_LOGO_URL: "/images/my-logo.svg"
    VITE_LOGO_WHITE_URL: "/images/my-logo-white.svg"
```

For organization forks, use `branding/` directory. See `branding/examples/sample/` for a template.

`applyBrandingStyles()` is called on app mount to inject CSS variables.

### Key Style Patterns

- **Header**: Uses `branding.primaryColor` (inline style), white text/icons
- **Sidebar**: Fixed position, transforms on open, `z-index: 50`
- **Main content**: `margin-left: 280px` when sidebar open
- **Terminal light mode**: CSS filter `invert(1) hue-rotate(180deg)` on display element

---

## Lab System

### Key Files

| File | Purpose |
|------|---------|
| `frontend/src/content/labs.ts` | Lab loader: fetches JSON or returns defaults |
| `labs/` | Lab pack source directory (examples, custom packs) |
| `frontend/public/labs/` | Served lab packs (copied from `labs/` at build) |
| `labs/README.md` | Lab pack schema and authoring guide |

### Lab Pack Loading (`VITE_LABS_URL`)

```bash
# Load from public folder (relative path)
VITE_LABS_URL=/labs/cka/labs.json

# Load from external URL
VITE_LABS_URL=https://example.com/labs.json

# No value = use built-in Getting Started labs
```

The loader in `labs.ts`:
1. Checks `import.meta.env.VITE_LABS_URL`
2. Fetches JSON (accepts `Lab[]` array or `{ labs: Lab[] }` object)
3. Falls back to default labs on error

### Lab Structure

```typescript
interface Lab {
  id: string;
  title: string;
  description: string;
  estimatedMinutes: number;
  useRealValidation?: boolean;  // true = SSH validation, false = mock
  tasks: LabTask[];
}

interface LabTask {
  id: string;
  title: string;
  instructions: string;  // Markdown
  hints: string[];
  validation?: {
    command: string;        // Shell command to run
    expectedOutput?: string; // Must match exactly (trimmed)
  };
}
```

### Default Labs

When no `VITE_LABS_URL` is set, the app uses built-in "Getting Started" and "Environment Check" labs with mock validation.

### Validation Flow

```
User clicks "Validate"
    │
    ▼
useRealValidation === true?
    │
    ├─ YES ─► POST /api/validate {command}
    │              │
    │              ▼
    │         SSH to test-ssh:22 (user: student)
    │              │
    │              ▼
    │         Execute command, get output
    │              │
    │              ▼
    │         Compare output.trim() === expectedOutput
    │
    └─ NO ──► Mock validation (70% pass rate, 1.5s delay)
```

---

## Terminal Component Details

### Key Technical Points

| Aspect | Implementation |
|--------|----------------|
| **Scale** | Dynamic via `calculateOptimalScale()` based on container size and `devicePixelRatio` |
| **Mouse coords** | Divided by current scale: `x: mouseState.x / scaleRef.current` |
| **Resize** | Debounced 100ms via `ResizeObserver`, recalculates scale |
| **Clipboard** | Right-click menu, `navigator.clipboard` API |
| **Focus** | `displayElementRef.current.focus()` after menu actions |
| **Connection params** | Includes scaled width/height in GUAC_WIDTH/GUAC_HEIGHT |

### Context Menu

```typescript
// Right-click triggers custom event
displayElement.addEventListener('contextmenu', (e) => {
  e.preventDefault();
  window.dispatchEvent(new CustomEvent('terminal-contextmenu', {
    detail: { x: e.clientX, y: e.clientY }
  }));
});

// React listens and shows menu
useEffect(() => {
  const handler = (e: CustomEvent) => setContextMenu({ x: e.detail.x, y: e.detail.y });
  window.addEventListener('terminal-contextmenu', handler);
  return () => window.removeEventListener('terminal-contextmenu', handler);
}, []);
```

---

## Common Tasks

### Running Tests

Use `docker-compose.test.yml` for testing (tests are excluded from production images):

```bash
# Run all tests once
docker compose -f docker-compose.test.yml run --rm frontend npm run test:run

# Watch mode (re-runs on changes)
docker compose -f docker-compose.test.yml run --rm frontend npm test

# Run specific test file
docker compose -f docker-compose.test.yml run --rm frontend npx vitest run tests/components/Login.test.tsx

# Run tests matching a pattern
docker compose -f docker-compose.test.yml run --rm frontend npx vitest run --testNamePattern="validates"
```

Test files are in `frontend/tests/`, mirroring `src/` structure:
```
frontend/tests/
├── components/    # Component tests (Login, Sidebar, etc.)
├── config/        # branding.test.ts
├── content/       # labs.test.ts
├── services/      # guacamole.test.ts
└── setup.ts       # Test setup (jest-dom matchers)
```

### Adding a New Lab

1. Edit `frontend/src/content/labs.ts`
2. Add to `labs` array:
```typescript
{
  id: 'new-lab',
  title: 'New Lab Title',
  description: 'Description',
  estimatedMinutes: 20,
  useRealValidation: true,  // or false for mock
  tasks: [
    {
      id: 'task-1',
      title: 'Task Title',
      instructions: `## Markdown instructions here`,
      hints: ['Hint 1', 'Hint 2'],
      validation: {
        command: 'echo "test" && echo PASS || echo FAIL',
        expectedOutput: 'PASS',
      },
    },
  ],
}
```
3. Vite hot-reloads automatically

### Modifying Styles

1. **Theme colors**: Edit `frontend/src/styles/theme.css`
2. **Component styles**: Edit corresponding `.css` file
3. **Header/layout**: Edit `frontend/src/App.css`

### Terminal Scaling

Terminal font size adapts automatically based on screen DPI and container size via `calculateOptimalScale()` in `Terminal.tsx`:

| DPI | Base Scale |
|-----|------------|
| ≥2.0 (Retina) | 0.6 |
| ≥1.5 (HiDPI) | 0.5 |
| <1.5 (Standard) | 0.4 |

Scale is further adjusted by container width and clamped between 0.3-0.8.

### Debug Validation

```bash
# Test SSH manually
docker compose exec test-ssh sh
# Run as student
su - student
# Test validation command
test -d ~/lab-work && echo PASS || echo FAIL
```

### Check Service Logs

```bash
docker compose logs -f frontend    # Vite dev server
docker compose logs -f guacamole   # Guacamole server
docker compose logs -f test-ssh    # SSH container
```

---

## Gotchas & Notes

1. **Guacamole keyboard**: Attaches to `displayElement`, not document. Click terminal to focus.

2. **Terminal invert for light mode**: Applied via CSS filter on the Guacamole display element (`> div`), not the container.

3. **Sidebar z-index**: Header/footer are `z-index: 100`, sidebar is `z-index: 50` - sidebar slides under header/footer.

4. **Validation API**: Implemented in Vite middleware (`vite.config.ts`), not a separate server. Uses `ssh2` package.

5. **Custom fonts**: Add to `public/fonts/`, declare in `theme.css`, set via `VITE_FONT_*` env vars.

6. **SSH connection**: Auto-created via `test-ssh-target/initdb.sql` when database initializes. If missing, run `docker compose down -v && docker compose up -d`.

7. **Platform**: Guacamole images require `platform: linux/amd64` in docker-compose for M1/M2 Macs.

8. **Branding**: Colors/fonts are applied at runtime via `applyBrandingStyles()` in App.tsx. Header color uses inline style from `branding.primaryColor`.

---

## File Quick Links

- **Main app**: `frontend/src/App.tsx`
- **Branding config**: `frontend/src/config/branding.ts`
- **Terminal**: `frontend/src/components/Terminal.tsx`
- **Lab content**: `frontend/src/content/labs.ts`
- **Theme**: `frontend/src/styles/theme.css`
- **Validation API**: `frontend/vite.config.ts` (middleware)
- **Docker setup**: `docker-compose.yml`
