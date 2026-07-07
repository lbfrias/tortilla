import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';

// We need to test the class, not the singleton, so we'll re-import after resetting modules
describe('GuacamoleService', () => {
  // Mock localStorage
  const localStorageMock = (() => {
    let store: Record<string, string> = {};
    return {
      getItem: vi.fn((key: string) => store[key] || null),
      setItem: vi.fn((key: string, value: string) => {
        store[key] = value;
      }),
      removeItem: vi.fn((key: string) => {
        delete store[key];
      }),
      clear: vi.fn(() => {
        store = {};
      }),
      get length() {
        return Object.keys(store).length;
      },
      key: vi.fn((index: number) => Object.keys(store)[index] || null),
    };
  })();

  // Store original values
  const originalFetch = global.fetch;
  const originalLocalStorage = global.localStorage;

  beforeEach(() => {
    // Reset mocks
    vi.clearAllMocks();
    localStorageMock.clear();
    
    // Set up localStorage mock
    Object.defineProperty(global, 'localStorage', {
      value: localStorageMock,
      writable: true,
    });
    
    // Reset fetch mock
    global.fetch = vi.fn();
  });

  afterEach(() => {
    // Restore originals
    global.fetch = originalFetch;
    Object.defineProperty(global, 'localStorage', {
      value: originalLocalStorage,
      writable: true,
    });
  });

  // Helper to get a fresh service instance
  const createFreshService = async () => {
    // Reset modules to get a fresh instance
    vi.resetModules();
    const module = await import('../../src/services/guacamole');
    return module.guacamoleService;
  };

  describe('authenticate()', () => {
    it('should authenticate successfully and store token', async () => {
      const service = await createFreshService();
      const mockAuthResponse = {
        authToken: 'test-token-123',
        username: 'testuser',
        dataSource: 'postgresql',
        availableDataSources: ['postgresql'],
      };

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve(mockAuthResponse),
      });

      const result = await service.authenticate('testuser', 'testpass');

      expect(result).toEqual(mockAuthResponse);
      expect(service.getToken()).toBe('test-token-123');
      expect(global.fetch).toHaveBeenCalledWith('/guacamole/api/tokens', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: expect.any(URLSearchParams),
      });

      // Verify the body contains correct credentials
      const callArgs = (global.fetch as ReturnType<typeof vi.fn>).mock.calls[0];
      const body = callArgs[1].body as URLSearchParams;
      expect(body.get('username')).toBe('testuser');
      expect(body.get('password')).toBe('testpass');
    });

    it('should save session to localStorage on successful auth', async () => {
      const service = await createFreshService();
      const mockAuthResponse = {
        authToken: 'test-token-456',
        username: 'testuser',
        dataSource: 'postgresql',
        availableDataSources: ['postgresql'],
      };

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve(mockAuthResponse),
      });

      await service.authenticate('testuser', 'testpass');

      expect(localStorageMock.setItem).toHaveBeenCalledWith(
        'guacamole_session',
        expect.any(String)
      );

      const storedSession = JSON.parse(
        localStorageMock.setItem.mock.calls[0][1]
      );
      expect(storedSession.token).toBe('test-token-456');
      expect(storedSession.username).toBe('testuser');
      expect(typeof storedSession.timestamp).toBe('number');
    });

    it('should throw error on failed authentication', async () => {
      const service = await createFreshService();

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: false,
        status: 401,
        statusText: 'Unauthorized',
      });

      await expect(
        service.authenticate('baduser', 'badpass')
      ).rejects.toThrow('Authentication failed');
    });

    it('should throw error on network failure', async () => {
      const service = await createFreshService();

      (global.fetch as ReturnType<typeof vi.fn>).mockRejectedValueOnce(
        new Error('Network error')
      );

      await expect(
        service.authenticate('testuser', 'testpass')
      ).rejects.toThrow('Network error');
    });
  });

  describe('getConnections()', () => {
    it('should fetch and parse connections correctly', async () => {
      const service = await createFreshService();
      
      // First authenticate
      const mockAuthResponse = {
        authToken: 'conn-token',
        username: 'testuser',
        dataSource: 'postgresql',
        availableDataSources: ['postgresql'],
      };

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve(mockAuthResponse),
      });

      await service.authenticate('testuser', 'testpass');

      // Now test getConnections
      const mockConnections = {
        '1': { identifier: '1', name: 'SSH Connection', protocol: 'ssh' },
        '2': { identifier: '2', name: 'VNC Connection', protocol: 'vnc' },
      };

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve(mockConnections),
      });

      const connections = await service.getConnections();

      expect(connections).toEqual([
        { identifier: '1', name: 'SSH Connection', protocol: 'ssh' },
        { identifier: '2', name: 'VNC Connection', protocol: 'vnc' },
      ]);

      // Verify fetch was called with token
      expect(global.fetch).toHaveBeenLastCalledWith(
        '/guacamole/api/session/data/postgresql/connections?token=conn-token'
      );
    });

    it('should throw error when not authenticated', async () => {
      const service = await createFreshService();

      await expect(service.getConnections()).rejects.toThrow('Not authenticated');
    });

    it('should throw error on API failure', async () => {
      const service = await createFreshService();

      // Authenticate first
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'test-token',
          username: 'testuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('testuser', 'testpass');

      // Make getConnections fail
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: false,
        status: 500,
        statusText: 'Internal Server Error',
      });

      await expect(service.getConnections()).rejects.toThrow('Failed to fetch connections');
    });

    it('should handle empty connections response', async () => {
      const service = await createFreshService();

      // Authenticate first
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'test-token',
          username: 'testuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('testuser', 'testpass');

      // Return empty connections
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({}),
      });

      const connections = await service.getConnections();
      expect(connections).toEqual([]);
    });
  });

  describe('clearSession() / logout', () => {
    it('should clear token and localStorage', async () => {
      const service = await createFreshService();

      // Set up a session first
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'clear-test-token',
          username: 'testuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('testuser', 'testpass');
      expect(service.getToken()).toBe('clear-test-token');

      // Clear session
      service.clearSession();

      expect(service.getToken()).toBeNull();
      expect(localStorageMock.removeItem).toHaveBeenCalledWith('guacamole_session');
    });
  });

  describe('Token storage in localStorage', () => {
    it('should store session with correct structure', async () => {
      const service = await createFreshService();
      const beforeTimestamp = Date.now();

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'storage-token',
          username: 'storageuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('storageuser', 'pass');
      const afterTimestamp = Date.now();

      const storedData = JSON.parse(localStorageMock.setItem.mock.calls[0][1]);
      
      expect(storedData).toHaveProperty('token', 'storage-token');
      expect(storedData).toHaveProperty('username', 'storageuser');
      expect(storedData.timestamp).toBeGreaterThanOrEqual(beforeTimestamp);
      expect(storedData.timestamp).toBeLessThanOrEqual(afterTimestamp);
    });
  });

  describe('Session expiry handling', () => {
    it('should return null for expired session', async () => {
      const service = await createFreshService();

      // Store an expired session (timestamp from 2 hours ago)
      const expiredSession = {
        token: 'expired-token',
        username: 'expireduser',
        timestamp: Date.now() - 2 * 60 * 60 * 1000, // 2 hours ago
      };
      localStorageMock.setItem('guacamole_session', JSON.stringify(expiredSession));
      localStorageMock.getItem.mockReturnValueOnce(JSON.stringify(expiredSession));

      const result = await service.restoreSession();

      expect(result).toBeNull();
      expect(localStorageMock.removeItem).toHaveBeenCalledWith('guacamole_session');
    });

    it('should restore valid non-expired session', async () => {
      const service = await createFreshService();

      // Store a valid session
      const validSession = {
        token: 'valid-token',
        username: 'validuser',
        timestamp: Date.now() - 30 * 60 * 1000, // 30 minutes ago (within 1 hour limit)
      };
      localStorageMock.getItem.mockReturnValueOnce(JSON.stringify(validSession));

      // Mock getConnections success (validates token)
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({}),
      });

      const result = await service.restoreSession();

      expect(result).toEqual({
        token: 'valid-token',
        username: 'validuser',
      });
    });

    it('should clear session if token validation fails during restore', async () => {
      const service = await createFreshService();

      const validSession = {
        token: 'invalid-token',
        username: 'user',
        timestamp: Date.now() - 10 * 60 * 1000, // 10 minutes ago
      };
      localStorageMock.getItem.mockReturnValueOnce(JSON.stringify(validSession));

      // Mock getConnections failure (token invalid)
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: false,
        status: 401,
      });

      const result = await service.restoreSession();

      expect(result).toBeNull();
      expect(localStorageMock.removeItem).toHaveBeenCalledWith('guacamole_session');
    });

    it('should return null when no session exists', async () => {
      const service = await createFreshService();
      localStorageMock.getItem.mockReturnValueOnce(null);

      const result = await service.restoreSession();

      expect(result).toBeNull();
    });

    it('should handle malformed JSON in localStorage', async () => {
      const service = await createFreshService();
      localStorageMock.getItem.mockReturnValueOnce('not valid json');

      const result = await service.restoreSession();

      expect(result).toBeNull();
      expect(localStorageMock.removeItem).toHaveBeenCalledWith('guacamole_session');
    });
  });

  describe('Error handling for API failures', () => {
    it('should handle JSON parse errors in authenticate', async () => {
      const service = await createFreshService();

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.reject(new Error('Invalid JSON')),
      });

      await expect(
        service.authenticate('testuser', 'testpass')
      ).rejects.toThrow('Invalid JSON');
    });

    it('should handle JSON parse errors in getConnections', async () => {
      const service = await createFreshService();

      // Authenticate first
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'test-token',
          username: 'testuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('testuser', 'testpass');

      // getConnections returns invalid JSON
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.reject(new Error('Invalid JSON response')),
      });

      await expect(service.getConnections()).rejects.toThrow('Invalid JSON response');
    });

    it('should handle network timeout', async () => {
      const service = await createFreshService();

      (global.fetch as ReturnType<typeof vi.fn>).mockRejectedValueOnce(
        new Error('Request timeout')
      );

      await expect(
        service.authenticate('testuser', 'testpass')
      ).rejects.toThrow('Request timeout');
    });
  });

  describe('getWebSocketUrl()', () => {
    it('should generate correct WebSocket URL when authenticated', async () => {
      const service = await createFreshService();

      // Authenticate first
      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'ws-token',
          username: 'testuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('testuser', 'testpass');

      const wsUrl = service.getWebSocketUrl('conn-1');

      expect(wsUrl).toContain('ws://');
      expect(wsUrl).toContain('/guacamole/websocket-tunnel');
      expect(wsUrl).toContain('token=ws-token');
    });

    it('should throw error when not authenticated', async () => {
      const service = await createFreshService();

      expect(() => service.getWebSocketUrl('conn-1')).toThrow('Not authenticated');
    });
  });

  describe('getTunnelUrl()', () => {
    it('should return correct tunnel URL', async () => {
      const service = await createFreshService();

      const tunnelUrl = service.getTunnelUrl();

      expect(tunnelUrl).toBe('/guacamole/websocket-tunnel');
    });
  });

  describe('getToken()', () => {
    it('should return null when not authenticated', async () => {
      const service = await createFreshService();

      expect(service.getToken()).toBeNull();
    });

    it('should return token when authenticated', async () => {
      const service = await createFreshService();

      (global.fetch as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
        ok: true,
        json: () => Promise.resolve({
          authToken: 'get-token-test',
          username: 'testuser',
          dataSource: 'postgresql',
          availableDataSources: ['postgresql'],
        }),
      });

      await service.authenticate('testuser', 'testpass');

      expect(service.getToken()).toBe('get-token-test');
    });
  });
});
