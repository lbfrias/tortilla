import { useState, FormEvent } from 'react';
import { branding } from '../config';

interface LoginProps {
  onLogin: (username: string, password: string) => Promise<void>;
  error: string | null;
  loading: boolean;
}

export function Login({ onLogin, error, loading }: LoginProps) {
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    await onLogin(username, password);
  };

  return (
    <div className="login-container" role="main" aria-label="Login page">
      <div className="login-box">
        <div className="login-logo" aria-hidden="true">
          {branding.logoUrl ? (
            <img src={branding.logoUrl} alt="" />
          ) : (
            <span className="login-logo-emoji">🌮</span>
          )}
        </div>
        <h1>{branding.appName}</h1>
        <p className="login-subtitle">Sign in to access your lab</p>

        <form onSubmit={handleSubmit} aria-label="Login form">
          <div className="form-group">
            <label htmlFor="username">Username</label>
            <input
              id="username"
              type="text"
              value={username}
              onChange={(e) => setUsername(e.target.value)}
              placeholder="Enter username"
              disabled={loading}
              autoFocus
              required
              aria-required="true"
              aria-describedby={error ? 'login-error' : undefined}
            />
          </div>

          <div className="form-group">
            <label htmlFor="password">Password</label>
            <input
              id="password"
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="Enter password"
              disabled={loading}
              required
              aria-required="true"
              aria-describedby={error ? 'login-error' : undefined}
            />
          </div>

          {error && (
            <div 
              id="login-error" 
              className="login-error" 
              role="alert" 
              aria-live="assertive"
            >
              {error}
            </div>
          )}

          <button 
            type="submit" 
            disabled={loading || !username || !password}
            aria-busy={loading}
            aria-label={loading ? 'Signing in, please wait' : 'Sign in to your account'}
          >
            {loading ? 'Signing in...' : 'Sign In'}
          </button>
        </form>
      </div>
    </div>
  );
}
