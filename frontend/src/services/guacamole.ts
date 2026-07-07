interface AuthToken {
  authToken: string;
  username: string;
  dataSource: string;
  availableDataSources: string[];
}

interface Connection {
  identifier: string;
  name: string;
  protocol: string;
}

interface StoredSession {
  token: string;
  username: string;
  timestamp: number;
}

const SESSION_KEY = 'guacamole_session';
const SESSION_MAX_AGE = 60 * 60 * 1000; // 1 hour in milliseconds

class GuacamoleService {
  private baseUrl = '/guacamole';
  private token: string | null = null;

  /**
   * Save session to localStorage
   */
  private saveSession(token: string, username: string): void {
    const session: StoredSession = {
      token,
      username,
      timestamp: Date.now(),
    };
    localStorage.setItem(SESSION_KEY, JSON.stringify(session));
  }

  /**
   * Load session from localStorage
   */
  private loadSession(): StoredSession | null {
    const stored = localStorage.getItem(SESSION_KEY);
    if (!stored) return null;
    
    try {
      const session: StoredSession = JSON.parse(stored);
      // Check if session is expired
      if (Date.now() - session.timestamp > SESSION_MAX_AGE) {
        this.clearSession();
        return null;
      }
      return session;
    } catch {
      this.clearSession();
      return null;
    }
  }

  /**
   * Clear stored session
   */
  clearSession(): void {
    localStorage.removeItem(SESSION_KEY);
    this.token = null;
  }

  /**
   * Try to restore session from localStorage
   * Returns auth data if valid, null if expired/invalid
   */
  async restoreSession(): Promise<{ token: string; username: string } | null> {
    const session = this.loadSession();
    if (!session) return null;

    // Validate the token is still valid by trying to fetch connections
    this.token = session.token;
    try {
      await this.getConnections();
      // Token is valid, update timestamp
      this.saveSession(session.token, session.username);
      return { token: session.token, username: session.username };
    } catch {
      // Token is invalid/expired
      this.clearSession();
      return null;
    }
  }

  async authenticate(username: string, password: string): Promise<AuthToken> {
    const response = await fetch(`${this.baseUrl}/api/tokens`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: new URLSearchParams({ username, password }),
    });
    if (!response.ok) {
      throw new Error('Authentication failed');
    }
    const data: AuthToken = await response.json();
    this.token = data.authToken;
    // Save session for persistence
    this.saveSession(data.authToken, username);
    return data;
  }

  async getConnections(): Promise<Connection[]> {
    if (!this.token) throw new Error('Not authenticated');
    const response = await fetch(
      `${this.baseUrl}/api/session/data/postgresql/connections?token=${this.token}`
    );
    if (!response.ok) {
      throw new Error('Failed to fetch connections');
    }
    const data = await response.json();
    return Object.values(data);
  }

  getWebSocketUrl(connectionId: string): string {
    if (!this.token) throw new Error('Not authenticated');
    const params = new URLSearchParams({
      token: this.token,
    });
    return `ws://${window.location.host}/guacamole/websocket-tunnel?${params}`;
  }

  getTunnelUrl(): string {
    return `${this.baseUrl}/websocket-tunnel`;
  }

  getToken(): string | null {
    return this.token;
  }
}

export const guacamoleService = new GuacamoleService();
