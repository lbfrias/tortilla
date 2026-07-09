import { useState, useEffect } from 'react';
import { Terminal } from './components/Terminal';
import { Login } from './components/Login';
import { LabPanel } from './components/LabPanel';
import { SplitPane } from './components/SplitPane';
import { Sidebar } from './components/Sidebar';
import { guacamoleService } from './services/guacamole';
import { loadLabs, defaultLabs, Lab, LabTask } from './content/labs';
import { branding, applyBrandingStyles } from './config';

interface Connection {
  identifier: string;
  name: string;
}

type ValidationState = 'idle' | 'validating' | 'passed' | 'failed';
type TaskValidationMap = Record<string, 'passed' | 'failed'>;
type Theme = 'dark' | 'light';

const LAB_PROGRESS_KEY = 'lab_progress';

interface LabProgress {
  currentLabId: string;
  currentTaskIndex: number;
  taskValidations: TaskValidationMap;
}

function App() {
  const [authenticated, setAuthenticated] = useState(false);
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [connections, setConnections] = useState<Connection[]>([]);
  const [selectedConnection, setSelectedConnection] = useState<string | null>(null);
  const [token, setToken] = useState<string | null>(null);
  const [loading, setLoading] = useState(true); // Start true for session check
  const [error, setError] = useState<string | null>(null);
  const [theme, setTheme] = useState<Theme>(() => {
    const saved = localStorage.getItem('theme');
    return (saved as Theme) || 'dark';
  });

  // Labs state - loaded async
  const [labs, setLabs] = useState<Lab[]>(defaultLabs);
  const [labsLoading, setLabsLoading] = useState(true);

  // Lab state
  const [currentLab, setCurrentLab] = useState<Lab>(defaultLabs[0]);
  const [currentTaskIndex, setCurrentTaskIndex] = useState(0);
  const [validationState, setValidationState] = useState<ValidationState>('idle');
  const [taskValidations, setTaskValidations] = useState<TaskValidationMap>({});

  // Apply branding styles on mount
  useEffect(() => {
    applyBrandingStyles(branding);
  }, []);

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
        console.error('[App] Failed to restore session:', err);
      } finally {
        setLoading(false);
      }
    };
    
    restoreSession();
  }, []);

  // Load labs on mount and restore progress
  useEffect(() => {
    let mounted = true;
    
    const initLabs = async () => {
      try {
        const loadedLabs = await loadLabs();
        if (mounted && loadedLabs.length > 0) {
          setLabs(loadedLabs);
          
          // Restore progress from localStorage
          const savedProgress = localStorage.getItem(LAB_PROGRESS_KEY);
          if (savedProgress) {
            try {
              const progress: LabProgress = JSON.parse(savedProgress);
              const savedLab = loadedLabs.find(l => l.id === progress.currentLabId);
              if (savedLab) {
                setCurrentLab(savedLab);
                setCurrentTaskIndex(Math.min(progress.currentTaskIndex, savedLab.tasks.length - 1));
                setTaskValidations(progress.taskValidations);
              } else {
                setCurrentLab(loadedLabs[0]);
              }
            } catch {
              setCurrentLab(loadedLabs[0]);
            }
          } else {
            setCurrentLab(loadedLabs[0]);
          }
        }
      } catch (err) {
        console.error('[App] Failed to load labs:', err);
      } finally {
        if (mounted) {
          setLabsLoading(false);
        }
      }
    };
    
    initLabs();
    return () => { mounted = false; };
  }, []);

  // Save progress when it changes
  useEffect(() => {
    if (!labsLoading && currentLab) {
      const progress: LabProgress = {
        currentLabId: currentLab.id,
        currentTaskIndex,
        taskValidations,
      };
      localStorage.setItem(LAB_PROGRESS_KEY, JSON.stringify(progress));
    }
  }, [currentLab, currentTaskIndex, taskValidations, labsLoading]);

  // Apply theme to document
  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('theme', theme);
  }, [theme]);

  const toggleTheme = () => {
    setTheme(prev => prev === 'dark' ? 'light' : 'dark');
  };

  const handleLogin = async (username: string, password: string) => {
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
    } finally {
      setLoading(false);
    }
  };

  const handleLogout = () => {
    guacamoleService.clearSession();
    setAuthenticated(false);
    setToken(null);
    setConnections([]);
    setSelectedConnection(null);
    setError(null);
    setValidationState('idle');
  };

  const handleTaskChange = (index: number) => {
    setCurrentTaskIndex(index);
    setValidationState('idle');
  };

  const handleValidate = async (task: LabTask) => {
    if (!task.validation) {
      setValidationState('failed');
      setTaskValidations(prev => ({ ...prev, [task.id]: 'failed' }));
      return;
    }

    setValidationState('validating');
    
    // Check if current lab uses real validation
    if (currentLab?.useRealValidation) {
      // Real SSH validation
      try {
        const response = await fetch('/api/validate', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            command: task.validation.command,
          }),
        });

        if (!response.ok) {
          setValidationState('failed');
          setTaskValidations(prev => ({ ...prev, [task.id]: 'failed' }));
          return;
        }

        const result = await response.json();
        
        // Check both exit code and output matching expectedOutput
        let passed = false;
        if (task.validation.expectedOutput) {
          // If expectedOutput is defined, check if output matches it (trim whitespace)
          passed = result.output.trim() === task.validation.expectedOutput.trim();
        } else {
          // If no expectedOutput is defined, just check exit code
          passed = result.success;
        }
        
        const finalState = passed ? 'passed' : 'failed';
        setValidationState(finalState);
        setTaskValidations(prev => ({ ...prev, [task.id]: finalState }));
      } catch (err) {
        setValidationState('failed');
        setTaskValidations(prev => ({ ...prev, [task.id]: 'failed' }));
      }
    } else {
      // Mock validation for demo labs
      setTimeout(() => {
        const passed = Math.random() > 0.3;
        const finalState = passed ? 'passed' : 'failed';
        setValidationState(finalState);
        setTaskValidations(prev => ({ ...prev, [task.id]: finalState }));
      }, 1500);
    }
  };

  const handleLabChange = (labId: string) => {
    const lab = labs.find((l) => l.id === labId);
    if (lab) {
      setCurrentLab(lab);
      setCurrentTaskIndex(0);
      setValidationState('idle');
      setTaskValidations({});
    }
  };

  // Show loading while checking session
  if (loading) {
    return (
      <div className="app-loading">
        <div className="loading-spinner"></div>
      </div>
    );
  }

  if (!authenticated || !token) {
    return <Login onLogin={handleLogin} error={error} loading={loading} />;
  }

  return (
    <div className={`app ${sidebarOpen ? 'sidebar-open' : ''}`}>
      <Sidebar
        isOpen={sidebarOpen}
        onToggle={() => setSidebarOpen(!sidebarOpen)}
        labs={labs}
        currentLab={currentLab}
        onLabChange={handleLabChange}
      />
      <header className="app-header" style={{ backgroundColor: branding.primaryColor }}>
        <div className="header-left">
          <button className="menu-btn" onClick={() => setSidebarOpen(!sidebarOpen)}>
            {sidebarOpen ? '✕' : '☰'}
          </button>
          {branding.logoWhiteUrl ? (
            <img 
              src={branding.logoWhiteUrl} 
              alt={branding.orgName || 'Logo'} 
              className="org-logo"
              onError={(e) => { e.currentTarget.style.display = 'none'; }}
            />
          ) : (
            <span className="org-logo-emoji">🌮</span>
          )}
          <h1>{branding.appName}</h1>
          <span className="current-module">{currentLab.title}</span>
        </div>
        <div className="header-right">
          {connections.length > 1 && (
            <select
              value={selectedConnection || ''}
              onChange={(e) => setSelectedConnection(e.target.value)}
            >
              {connections.map((conn) => (
                <option key={conn.identifier} value={conn.identifier}>
                  {conn.name}
                </option>
              ))}
            </select>
          )}
          <button 
            className="theme-toggle" 
            onClick={toggleTheme}
            title={`Switch to ${theme === 'dark' ? 'light' : 'dark'} mode`}
          >
            {theme === 'dark' ? (
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                <circle cx="12" cy="12" r="5"/>
                <path d="M12 1v2M12 21v2M4.22 4.22l1.42 1.42M18.36 18.36l1.42 1.42M1 12h2M21 12h2M4.22 19.78l1.42-1.42M18.36 5.64l1.42-1.42"/>
              </svg>
            ) : (
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                <path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>
              </svg>
            )}
          </button>
          <span className="connection-status">● Connected</span>
          <button className="logout-btn" onClick={handleLogout}>
            Logout
          </button>
        </div>
      </header>

      <main className="app-main">
        <SplitPane
          left={
            <LabPanel
              lab={currentLab}
              currentTaskIndex={currentTaskIndex}
              onTaskChange={handleTaskChange}
              onValidate={handleValidate}
              validationState={validationState}
              taskValidations={taskValidations}
            />
          }
          right={
            <div className="terminal-wrapper">
              {selectedConnection && (
                <Terminal connectionId={selectedConnection} token={token} />
              )}
            </div>
          }
          defaultLeftWidth={50}
        />
      </main>

      <footer className="app-footer">
        <span>Lab: {currentLab.title}</span>
        <span>Estimated time: {currentLab.estimatedMinutes} minutes</span>
        <span>Task {currentTaskIndex + 1} of {currentLab.tasks.length}</span>
      </footer>
    </div>
  );
}

export default App;
