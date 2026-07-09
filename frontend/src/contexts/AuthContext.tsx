import { createContext, useContext, useState, useEffect, useCallback, type ReactNode } from 'react';
import { guacamoleService } from '../services/guacamole';

export interface Connection {
  identifier: string;
  name: string;
}

interface AuthState {
  authenticated: boolean;
  token: string | null;
  connections: Connection[];
  selectedConnection: string | null;
  loading: boolean;
  error: string | null;
}

interface AuthContextValue extends AuthState {
  login: (username: string, password: string) => Promise<void>;
  logout: () => void;
  selectConnection: (connectionId: string) => void;
}

const AuthContext = createContext<AuthContextValue | null>(null);

interface AuthProviderProps {
  children: ReactNode;
}

export function AuthProvider({ children }: AuthProviderProps) {
  const [authenticated, setAuthenticated] = useState(false);
  const [token, setToken] = useState<string | null>(null);
  const [connections, setConnections] = useState<Connection[]>([]);
  const [selectedConnection, setSelectedConnection] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Try to restore session on mount
  useEffect(() => {
    const restoreSession = async () => {
      try {
        const session = await guacamoleService.restoreSession();
        if (session) {
          setToken(session.token);
          setAuthenticated(true);
          const connectionList = await guacamoleService.getConnections();
          setConnections(connectionList);
          if (connectionList.length > 0) {
            setSelectedConnection(connectionList[0].identifier);
          }
        }
      } catch (err) {
        console.error('[AuthContext] Failed to restore session:', err);
      } finally {
        setLoading(false);
      }
    };

    restoreSession();
  }, []);

  const login = useCallback(async (username: string, password: string) => {
    setLoading(true);
    setError(null);
    try {
      const authData = await guacamoleService.authenticate(username, password);
      setToken(authData.authToken);
      setAuthenticated(true);
      const connectionList = await guacamoleService.getConnections();
      setConnections(connectionList);
      if (connectionList.length > 0) {
        setSelectedConnection(connectionList[0].identifier);
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Authentication failed');
      throw err;
    } finally {
      setLoading(false);
    }
  }, []);

  const logout = useCallback(() => {
    guacamoleService.clearSession();
    setAuthenticated(false);
    setToken(null);
    setConnections([]);
    setSelectedConnection(null);
    setError(null);
  }, []);

  const selectConnection = useCallback((connectionId: string) => {
    setSelectedConnection(connectionId);
  }, []);

  const value: AuthContextValue = {
    authenticated,
    token,
    connections,
    selectedConnection,
    loading,
    error,
    login,
    logout,
    selectConnection,
  };

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
}
