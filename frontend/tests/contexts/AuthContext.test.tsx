import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { AuthProvider, useAuth } from '../../src/contexts/AuthContext';
import { guacamoleService } from '../../src/services/guacamole';

// Mock the guacamole service
vi.mock('../../src/services/guacamole', () => ({
  guacamoleService: {
    restoreSession: vi.fn(),
    authenticate: vi.fn(),
    getConnections: vi.fn(),
    clearSession: vi.fn(),
  },
}));

// Test component that uses the auth context
function TestConsumer() {
  const auth = useAuth();
  
  const handleLogin = async () => {
    try {
      await auth.login('testuser', 'testpass');
    } catch {
      // Error is stored in context, no need to handle here
    }
  };
  
  return (
    <div>
      <span data-testid="authenticated">{String(auth.authenticated)}</span>
      <span data-testid="token">{auth.token || 'null'}</span>
      <span data-testid="loading">{String(auth.loading)}</span>
      <span data-testid="error">{auth.error || 'null'}</span>
      <span data-testid="connections">{auth.connections.length}</span>
      <span data-testid="selectedConnection">{auth.selectedConnection || 'null'}</span>
      <button onClick={handleLogin}>Login</button>
      <button onClick={auth.logout}>Logout</button>
      <button onClick={() => auth.selectConnection('conn-2')}>Select Conn 2</button>
    </div>
  );
}

describe('AuthContext', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    // Default: no existing session
    vi.mocked(guacamoleService.restoreSession).mockResolvedValue(null);
  });

  afterEach(() => {
    vi.resetAllMocks();
  });

  describe('useAuth hook', () => {
    it('throws error when used outside AuthProvider', () => {
      // Suppress console.error for this test
      const consoleSpy = vi.spyOn(console, 'error').mockImplementation(() => {});
      
      expect(() => {
        render(<TestConsumer />);
      }).toThrow('useAuth must be used within an AuthProvider');
      
      consoleSpy.mockRestore();
    });
  });

  describe('AuthProvider', () => {
    it('renders children', async () => {
      render(
        <AuthProvider>
          <div data-testid="child">Hello</div>
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('child')).toHaveTextContent('Hello');
      });
    });

    it('provides initial unauthenticated state after session check', async () => {
      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      // Wait for loading to complete
      await waitFor(() => {
        expect(screen.getByTestId('loading')).toHaveTextContent('false');
      });

      expect(screen.getByTestId('authenticated')).toHaveTextContent('false');
      expect(screen.getByTestId('token')).toHaveTextContent('null');
      expect(screen.getByTestId('error')).toHaveTextContent('null');
    });

    it('restores existing session on mount', async () => {
      vi.mocked(guacamoleService.restoreSession).mockResolvedValue({
        token: 'restored-token',
      });
      vi.mocked(guacamoleService.getConnections).mockResolvedValue([
        { identifier: 'conn-1', name: 'Connection 1' },
      ]);

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('loading')).toHaveTextContent('false');
      });

      expect(screen.getByTestId('authenticated')).toHaveTextContent('true');
      expect(screen.getByTestId('token')).toHaveTextContent('restored-token');
      expect(screen.getByTestId('connections')).toHaveTextContent('1');
      expect(screen.getByTestId('selectedConnection')).toHaveTextContent('conn-1');
    });

    it('handles session restore failure gracefully', async () => {
      vi.mocked(guacamoleService.restoreSession).mockRejectedValue(new Error('Network error'));

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('loading')).toHaveTextContent('false');
      });

      // Should still render in unauthenticated state
      expect(screen.getByTestId('authenticated')).toHaveTextContent('false');
    });
  });

  describe('login', () => {
    it('authenticates user and loads connections', async () => {
      const user = userEvent.setup();
      vi.mocked(guacamoleService.authenticate).mockResolvedValue({
        authToken: 'new-token',
        username: 'testuser',
        dataSource: 'default',
      });
      vi.mocked(guacamoleService.getConnections).mockResolvedValue([
        { identifier: 'conn-1', name: 'SSH Connection' },
        { identifier: 'conn-2', name: 'RDP Connection' },
      ]);

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      // Wait for initial load
      await waitFor(() => {
        expect(screen.getByTestId('loading')).toHaveTextContent('false');
      });

      // Login
      await user.click(screen.getByText('Login'));

      await waitFor(() => {
        expect(screen.getByTestId('authenticated')).toHaveTextContent('true');
      });

      expect(screen.getByTestId('token')).toHaveTextContent('new-token');
      expect(screen.getByTestId('connections')).toHaveTextContent('2');
      expect(screen.getByTestId('selectedConnection')).toHaveTextContent('conn-1');
      expect(guacamoleService.authenticate).toHaveBeenCalledWith('testuser', 'testpass');
    });

    it('sets error on login failure', async () => {
      const user = userEvent.setup();
      vi.mocked(guacamoleService.authenticate).mockRejectedValue(new Error('Invalid credentials'));

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('loading')).toHaveTextContent('false');
      });

      // Click login - the error is caught in the TestConsumer onClick handler
      await user.click(screen.getByText('Login'));

      await waitFor(() => {
        expect(screen.getByTestId('error')).toHaveTextContent('Invalid credentials');
      });
      expect(screen.getByTestId('authenticated')).toHaveTextContent('false');
    });

    it('handles empty connections list', async () => {
      const user = userEvent.setup();
      vi.mocked(guacamoleService.authenticate).mockResolvedValue({
        authToken: 'token',
        username: 'user',
        dataSource: 'default',
      });
      vi.mocked(guacamoleService.getConnections).mockResolvedValue([]);

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('loading')).toHaveTextContent('false');
      });

      await user.click(screen.getByText('Login'));

      await waitFor(() => {
        expect(screen.getByTestId('authenticated')).toHaveTextContent('true');
      });

      expect(screen.getByTestId('connections')).toHaveTextContent('0');
      expect(screen.getByTestId('selectedConnection')).toHaveTextContent('null');
    });
  });

  describe('logout', () => {
    it('clears session and resets state', async () => {
      const user = userEvent.setup();
      
      // Setup authenticated state
      vi.mocked(guacamoleService.restoreSession).mockResolvedValue({
        token: 'existing-token',
      });
      vi.mocked(guacamoleService.getConnections).mockResolvedValue([
        { identifier: 'conn-1', name: 'Connection 1' },
      ]);

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('authenticated')).toHaveTextContent('true');
      });

      // Logout
      await user.click(screen.getByText('Logout'));

      expect(screen.getByTestId('authenticated')).toHaveTextContent('false');
      expect(screen.getByTestId('token')).toHaveTextContent('null');
      expect(screen.getByTestId('connections')).toHaveTextContent('0');
      expect(screen.getByTestId('selectedConnection')).toHaveTextContent('null');
      expect(guacamoleService.clearSession).toHaveBeenCalled();
    });
  });

  describe('selectConnection', () => {
    it('updates selected connection', async () => {
      const user = userEvent.setup();
      
      vi.mocked(guacamoleService.restoreSession).mockResolvedValue({
        token: 'token',
      });
      vi.mocked(guacamoleService.getConnections).mockResolvedValue([
        { identifier: 'conn-1', name: 'Connection 1' },
        { identifier: 'conn-2', name: 'Connection 2' },
      ]);

      render(
        <AuthProvider>
          <TestConsumer />
        </AuthProvider>
      );

      await waitFor(() => {
        expect(screen.getByTestId('selectedConnection')).toHaveTextContent('conn-1');
      });

      await user.click(screen.getByText('Select Conn 2'));

      expect(screen.getByTestId('selectedConnection')).toHaveTextContent('conn-2');
    });
  });
});
