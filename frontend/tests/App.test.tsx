import { render, screen, waitFor, act } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, it, expect, vi, beforeEach, afterEach, Mock } from 'vitest';
import App from '../src/App';
import { Lab } from '../src/content/labs';

// Mock guacamoleService
vi.mock('../src/services/guacamole', () => ({
  guacamoleService: {
    restoreSession: vi.fn(),
    authenticate: vi.fn(),
    getConnections: vi.fn(),
    clearSession: vi.fn(),
  },
}));

// Mock Terminal component (complex WebSocket)
vi.mock('../src/components/Terminal', () => ({
  Terminal: ({ connectionId, token }: { connectionId: string; token: string }) => (
    <div data-testid="mock-terminal">
      Terminal: {connectionId} | Token: {token?.substring(0, 8)}...
    </div>
  ),
}));

// Mock loadLabs function
vi.mock('../src/content/labs', async (importOriginal) => {
  const actual = await importOriginal<typeof import('../src/content/labs')>();
  return {
    ...actual,
    loadLabs: vi.fn(),
  };
});

// Mock branding config
vi.mock('../src/config', () => ({
  branding: {
    appName: 'Test Lab App',
    orgName: 'Test Org',
    primaryColor: '#0891B2',
    logoWhiteUrl: null,
  },
  applyBrandingStyles: vi.fn(),
}));

// Import mocked modules
import { guacamoleService } from '../src/services/guacamole';
import { loadLabs, defaultLabs } from '../src/content/labs';

const mockLabs: Lab[] = [
  {
    id: 'lab-1',
    title: 'First Lab',
    description: 'First lab description',
    estimatedMinutes: 10,
    useRealValidation: false,
    tasks: [
      {
        id: 'task-1-1',
        title: 'Task 1',
        instructions: '## Task 1 Instructions\n\nDo something.',
        hints: ['Hint A'],
        validation: { command: 'echo PASS', expectedOutput: 'PASS' },
      },
      {
        id: 'task-1-2',
        title: 'Task 2',
        instructions: '## Task 2 Instructions',
        hints: [],
        validation: { command: 'echo OK', expectedOutput: 'OK' },
      },
    ],
  },
  {
    id: 'lab-2',
    title: 'Second Lab',
    description: 'Second lab description',
    estimatedMinutes: 20,
    useRealValidation: false,
    tasks: [
      {
        id: 'task-2-1',
        title: 'Lab 2 Task 1',
        instructions: '## Lab 2 Task',
        hints: [],
        validation: { command: 'echo YES', expectedOutput: 'YES' },
      },
    ],
  },
];

const mockConnections = [
  { identifier: 'conn-1', name: 'SSH Connection', protocol: 'ssh' },
];

describe('App', () => {
  let localStorageMock: Record<string, string>;

  beforeEach(() => {
    // Reset localStorage mock
    localStorageMock = {};
    vi.spyOn(Storage.prototype, 'getItem').mockImplementation((key) => localStorageMock[key] || null);
    vi.spyOn(Storage.prototype, 'setItem').mockImplementation((key, value) => {
      localStorageMock[key] = value;
    });
    vi.spyOn(Storage.prototype, 'removeItem').mockImplementation((key) => {
      delete localStorageMock[key];
    });

    // Reset all mocks
    vi.clearAllMocks();
    
    // Default mock implementations
    (guacamoleService.restoreSession as Mock).mockResolvedValue(null);
    (guacamoleService.getConnections as Mock).mockResolvedValue(mockConnections);
    (loadLabs as Mock).mockResolvedValue(mockLabs);
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  // =========================================================================
  // 1. Initial Render Tests
  // =========================================================================
  describe('Initial Render', () => {
    it('shows loading spinner initially', () => {
      // Keep restoreSession pending
      (guacamoleService.restoreSession as Mock).mockImplementation(() => new Promise(() => {}));
      
      render(<App />);
      
      expect(document.querySelector('.loading-spinner')).toBeInTheDocument();
    });

    it('shows login page when not authenticated', async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue(null);
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByText('Test Lab App')).toBeInTheDocument();
        expect(screen.getByLabelText(/username/i)).toBeInTheDocument();
        expect(screen.getByLabelText(/password/i)).toBeInTheDocument();
      });
    });

    it('shows main app when session is restored', async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'restored-token-123',
        username: 'student',
      });
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByText('Test Lab App')).toBeInTheDocument();
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
        expect(screen.getByText('● Connected')).toBeInTheDocument();
      });
    });
  });

  // =========================================================================
  // 2. Authentication Flow Tests
  // =========================================================================
  describe('Authentication Flow', () => {
    it('authenticates user and shows main app', async () => {
      const user = userEvent.setup();
      (guacamoleService.authenticate as Mock).mockResolvedValue({
        authToken: 'new-token-456',
        username: 'student',
        dataSource: 'postgresql',
        availableDataSources: ['postgresql'],
      });
      
      render(<App />);
      
      // Wait for login form
      await waitFor(() => {
        expect(screen.getByLabelText(/username/i)).toBeInTheDocument();
      });
      
      // Fill in credentials
      await user.type(screen.getByLabelText(/username/i), 'student');
      await user.type(screen.getByLabelText(/password/i), 'student');
      await user.click(screen.getByRole('button', { name: /sign in/i }));
      
      // Wait for main app
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
        expect(screen.getByText('Logout')).toBeInTheDocument();
      });
      
      expect(guacamoleService.authenticate).toHaveBeenCalledWith('student', 'student');
      expect(guacamoleService.getConnections).toHaveBeenCalled();
    });

    it('shows error message on authentication failure', async () => {
      const user = userEvent.setup();
      (guacamoleService.authenticate as Mock).mockRejectedValue(new Error('Invalid credentials'));
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByLabelText(/username/i)).toBeInTheDocument();
      });
      
      await user.type(screen.getByLabelText(/username/i), 'wrong');
      await user.type(screen.getByLabelText(/password/i), 'wrong');
      await user.click(screen.getByRole('button', { name: /sign in/i }));
      
      await waitFor(() => {
        expect(screen.getByText('Invalid credentials')).toBeInTheDocument();
      });
    });

    it('logs out and returns to login page', async () => {
      const user = userEvent.setup();
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
      
      render(<App />);
      
      // Wait for main app
      await waitFor(() => {
        expect(screen.getByText('Logout')).toBeInTheDocument();
      });
      
      // Click logout
      await user.click(screen.getByText('Logout'));
      
      // Should be back to login
      await waitFor(() => {
        expect(screen.getByLabelText(/username/i)).toBeInTheDocument();
      });
      
      expect(guacamoleService.clearSession).toHaveBeenCalled();
    });
  });

  // =========================================================================
  // 3. Theme Toggle Tests
  // =========================================================================
  describe('Theme Toggle', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('defaults to dark theme', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
    });

    it('toggles theme from dark to light', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Click theme toggle (uses aria-label)
      const themeButton = screen.getByRole('button', { name: /switch to light mode/i });
      await user.click(themeButton);
      
      expect(document.documentElement.getAttribute('data-theme')).toBe('light');
      expect(localStorageMock['theme']).toBe('light');
    });

    it('toggles theme from light to dark', async () => {
      const user = userEvent.setup();
      localStorageMock['theme'] = 'light';
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Click theme toggle (uses aria-label)
      const themeButton = screen.getByRole('button', { name: /switch to dark mode/i });
      await user.click(themeButton);
      
      expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
      expect(localStorageMock['theme']).toBe('dark');
    });

    it('restores theme from localStorage', async () => {
      localStorageMock['theme'] = 'light';
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    });
  });

  // =========================================================================
  // 4. Sidebar Toggle Tests
  // =========================================================================
  describe('Sidebar Toggle', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('sidebar is closed by default', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      const appContainer = document.querySelector('.app');
      expect(appContainer).not.toHaveClass('sidebar-open');
    });

    it('opens sidebar when menu button clicked', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Click menu button (has aria-label)
      await user.click(screen.getByRole('button', { name: /open module navigation/i }));
      
      const appContainer = document.querySelector('.app');
      expect(appContainer).toHaveClass('sidebar-open');
      expect(screen.getByText('Modules')).toBeInTheDocument();
    });

    it('closes sidebar when close button clicked', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Open sidebar
      await user.click(screen.getByRole('button', { name: /open module navigation/i }));
      
      // Close sidebar via header menu button (use more specific selector)
      const menuButtons = screen.getAllByRole('button', { name: /close module navigation/i });
      await user.click(menuButtons[1]); // The header button is second
      
      const appContainer = document.querySelector('.app');
      expect(appContainer).not.toHaveClass('sidebar-open');
    });

    it('displays available labs in sidebar', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Open sidebar
      await user.click(screen.getByRole('button', { name: /open module navigation/i }));
      
      // Wait for sidebar content to be visible
      await waitFor(() => {
        expect(screen.getByText('Modules')).toBeInTheDocument();
      });
      
      // Check labs are displayed in sidebar (use within to scope to sidebar)
      const sidebar = document.querySelector('.sidebar');
      expect(sidebar).toBeInTheDocument();
      expect(sidebar).toHaveTextContent('First Lab');
      expect(sidebar).toHaveTextContent('Second Lab');
    });
  });

  // =========================================================================
  // 5. Lab Navigation Tests
  // =========================================================================
  describe('Lab Navigation', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('displays first lab by default', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Check current lab title in header
      const header = document.querySelector('.app-header');
      expect(header).toHaveTextContent('First Lab');
      // Check footer shows lab info
      const footer = document.querySelector('.app-footer');
      expect(footer).toHaveTextContent('Lab: First Lab');
    });

    it('switches lab when selecting from sidebar', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Open sidebar
      await user.click(screen.getByRole('button', { name: /open module navigation/i }));
      
      // Click on second lab
      await user.click(screen.getByText('Second Lab'));
      
      // Should switch to second lab
      await waitFor(() => {
        expect(screen.getByText(/Lab: Second Lab/)).toBeInTheDocument();
        expect(screen.getByText('Lab 2 Task 1')).toBeInTheDocument();
      });
    });

    it('resets task index when switching labs', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Navigate to second task
      await user.click(screen.getByRole('button', { name: /next/i }));
      
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 2 of 2');
      });
      
      // Open sidebar and switch labs
      await user.click(screen.getByRole('button', { name: /open module navigation/i }));
      await user.click(screen.getByText('Second Lab'));
      
      // Should be on task 1 of new lab
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 1 of 1');
      });
    });
  });

  // =========================================================================
  // 6. Task Navigation Tests
  // =========================================================================
  describe('Task Navigation', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('displays first task by default', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Check task progress in lab panel (use more specific selector)
      const labPanel = document.querySelector('.lab-panel');
      expect(labPanel).toHaveTextContent('Task 1 of 2');
      expect(labPanel).toHaveTextContent('Task 1');
    });

    it('navigates to next task', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      await user.click(screen.getByRole('button', { name: /next/i }));
      
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 2 of 2');
        expect(labPanel).toHaveTextContent('Task 2');
      });
    });

    it('navigates to previous task', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Go to task 2
      await user.click(screen.getByRole('button', { name: /next/i }));
      
      // Go back to task 1
      await user.click(screen.getByRole('button', { name: /previous/i }));
      
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 1 of 2');
      });
    });

    it('disables previous button on first task', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      expect(screen.getByRole('button', { name: /previous/i })).toBeDisabled();
    });

    it('disables next button on last task', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Navigate to last task
      await user.click(screen.getByRole('button', { name: /next/i }));
      
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 2 of 2');
        expect(screen.getByRole('button', { name: /next/i })).toBeDisabled();
      });
    });

    it('navigates via task dots', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Click second task dot
      const dots = document.querySelectorAll('.task-dot');
      await user.click(dots[1]);
      
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 2 of 2');
      });
    });
  });

  // =========================================================================
  // 7. Validation State Tests
  // =========================================================================
  describe('Validation State', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('shows validate button in idle state', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Use aria-label instead of text
      expect(screen.getByRole('button', { name: /validate current task/i })).toBeInTheDocument();
    });

    it('shows validating state during validation', async () => {
      const user = userEvent.setup();
      vi.useFakeTimers({ shouldAdvanceTime: true });
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Click validate (mock validation has delay)
      await user.click(screen.getByRole('button', { name: /validate current task/i }));
      
      // Should show validating state
      const validateBtn = document.querySelector('.validate-button');
      expect(validateBtn).toHaveTextContent(/validating/i);
      expect(validateBtn).toBeDisabled();
      
      vi.useRealTimers();
    });

    it('resets validation state when changing tasks', async () => {
      const user = userEvent.setup();
      vi.useFakeTimers({ shouldAdvanceTime: true });
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Start validation
      await user.click(screen.getByRole('button', { name: /validate current task/i }));
      
      // Advance timer to complete validation
      await act(async () => {
        vi.advanceTimersByTime(2000);
      });
      
      // Navigate to next task
      await user.click(screen.getByRole('button', { name: /next/i }));
      
      // Should reset to idle
      await waitFor(() => {
        const validateBtn = document.querySelector('.validate-button');
        expect(validateBtn).toHaveClass('idle');
      });
      
      vi.useRealTimers();
    });
  });

  // =========================================================================
  // 8. Loading State (Labs Loading Skeleton)
  // =========================================================================
  describe('Loading State', () => {
    it('shows loading skeleton while labs are loading', async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
      
      // Make loadLabs hang
      (loadLabs as Mock).mockImplementation(() => new Promise(() => {}));
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Should show skeleton loader
      const skeleton = document.querySelector('.lab-loading-skeleton');
      expect(skeleton).toBeInTheDocument();
    });

    it('shows lab panel after labs finish loading', async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
      (loadLabs as Mock).mockResolvedValue(mockLabs);
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Should show lab panel content
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 1');
        expect(screen.getByRole('button', { name: /validate current task/i })).toBeInTheDocument();
      });
    });
  });

  // =========================================================================
  // 9. LocalStorage Persistence Tests
  // =========================================================================
  describe('LocalStorage Persistence', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('saves theme preference to localStorage', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Toggle theme
      await user.click(screen.getByRole('button', { name: /switch to light mode/i }));
      
      expect(localStorageMock['theme']).toBe('light');
    });

    it('saves lab progress to localStorage', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Wait for labs to load
      await waitFor(() => {
        expect(screen.getByText('Task 1')).toBeInTheDocument();
      });
      
      // Navigate to task 2
      await user.click(screen.getByRole('button', { name: /next/i }));
      
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 2 of 2');
      });
      
      // Check localStorage
      const progress = JSON.parse(localStorageMock['lab_progress'] || '{}');
      expect(progress.currentLabId).toBe('lab-1');
      expect(progress.currentTaskIndex).toBe(1);
    });

    it('restores lab progress from localStorage', async () => {
      // Set saved progress
      localStorageMock['lab_progress'] = JSON.stringify({
        currentLabId: 'lab-2',
        currentTaskIndex: 0,
        taskValidations: { 'task-1-1': 'passed' },
      });
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Should restore to second lab
      await waitFor(() => {
        expect(screen.getByText(/Lab: Second Lab/)).toBeInTheDocument();
      });
    });

    it('handles invalid progress gracefully', async () => {
      // Set invalid progress
      localStorageMock['lab_progress'] = 'invalid-json{';
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Should default to first lab
      await waitFor(() => {
        expect(screen.getByText(/Lab: First Lab/)).toBeInTheDocument();
      });
    });

    it('falls back to first lab if saved lab not found', async () => {
      // Set progress with non-existent lab
      localStorageMock['lab_progress'] = JSON.stringify({
        currentLabId: 'non-existent-lab',
        currentTaskIndex: 0,
        taskValidations: {},
      });
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Should default to first lab
      await waitFor(() => {
        expect(screen.getByText(/Lab: First Lab/)).toBeInTheDocument();
      });
    });

    it('clamps task index if saved index exceeds task count', async () => {
      // Set progress with task index out of range
      localStorageMock['lab_progress'] = JSON.stringify({
        currentLabId: 'lab-1',
        currentTaskIndex: 99, // Way too high
        taskValidations: {},
      });
      
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Should clamp to last task
      await waitFor(() => {
        const labPanel = document.querySelector('.lab-panel');
        expect(labPanel).toHaveTextContent('Task 2 of 2');
      });
    });
  });

  // =========================================================================
  // Footer Display Tests
  // =========================================================================
  describe('Footer Display', () => {
    beforeEach(async () => {
      (guacamoleService.restoreSession as Mock).mockResolvedValue({
        token: 'token-123',
        username: 'student',
      });
    });

    it('displays lab info in footer', async () => {
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      await waitFor(() => {
        const footer = document.querySelector('.app-footer');
        expect(footer).toHaveTextContent('Lab: First Lab');
        expect(footer).toHaveTextContent('Estimated time: 10 minutes');
        expect(footer).toHaveTextContent('Task 1 of 2');
      });
    });

    it('updates footer when switching labs', async () => {
      const user = userEvent.setup();
      render(<App />);
      
      await waitFor(() => {
        expect(screen.getByTestId('mock-terminal')).toBeInTheDocument();
      });
      
      // Open sidebar and switch to second lab
      await user.click(screen.getByRole('button', { name: /open module navigation/i }));
      await user.click(screen.getByText('Second Lab'));
      
      await waitFor(() => {
        const footer = document.querySelector('.app-footer');
        expect(footer).toHaveTextContent('Lab: Second Lab');
        expect(footer).toHaveTextContent('Estimated time: 20 minutes');
        expect(footer).toHaveTextContent('Task 1 of 1');
      });
    });
  });
});
