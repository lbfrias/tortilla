import { useState, useEffect } from 'react';
import { Terminal } from './components/Terminal';
import { Login } from './components/Login';
import { LabPanel } from './components/LabPanel';
import { SplitPane } from './components/SplitPane';
import { Sidebar } from './components/Sidebar';
import { LabLoadingSkeleton } from './components/LoadingSkeleton';
import { ErrorBoundary } from './components/ErrorBoundary';
import { loadLabs, defaultLabs, Lab, LabTask } from './content/labs';
import { branding, applyBrandingStyles } from './config';
import { AuthProvider, useAuth, ThemeProvider, useTheme } from './contexts';
import {
  STORAGE_KEYS,
  MOCK_VALIDATION_DELAY_MS,
  MOCK_VALIDATION_PASS_RATE,
} from './constants';

type ValidationState = 'idle' | 'validating' | 'passed' | 'failed';
type TaskValidationMap = Record<string, 'passed' | 'failed'>;

interface LabProgress {
  currentLabId: string;
  currentTaskIndex: number;
  taskValidations: TaskValidationMap;
}

function AppContent() {
  const { authenticated, token, connections, selectedConnection, loading, error, login, logout, selectConnection } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const [sidebarOpen, setSidebarOpen] = useState(false);

  // Labs state - loaded async
  const [labs, setLabs] = useState<Lab[]>(defaultLabs);
  const [labsLoading, setLabsLoading] = useState(true);

  // Lab state
  const [currentLab, setCurrentLab] = useState<Lab>(defaultLabs[0]);
  const [currentTaskIndex, setCurrentTaskIndex] = useState(0);
  const [validationState, setValidationState] = useState<ValidationState>('idle');
  const [taskValidations, setTaskValidations] = useState<TaskValidationMap>({});

  // Load labs on mount and restore progress
  useEffect(() => {
    let mounted = true;
    
    const initLabs = async () => {
      try {
        const loadedLabs = await loadLabs();
        if (mounted && loadedLabs.length > 0) {
          setLabs(loadedLabs);
          
          // Restore progress from localStorage
          const savedProgress = localStorage.getItem(STORAGE_KEYS.LAB_PROGRESS);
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
      localStorage.setItem(STORAGE_KEYS.LAB_PROGRESS, JSON.stringify(progress));
    }
  }, [currentLab, currentTaskIndex, taskValidations, labsLoading]);

  const handleLogin = async (username: string, password: string) => {
    try {
      await login(username, password);
    } catch {
      // Error is handled in context
    }
  };

  const handleLogout = () => {
    logout();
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
        const passed = Math.random() > (1 - MOCK_VALIDATION_PASS_RATE);
        const finalState = passed ? 'passed' : 'failed';
        setValidationState(finalState);
        setTaskValidations(prev => ({ ...prev, [task.id]: finalState }));
      }, MOCK_VALIDATION_DELAY_MS);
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
      <div className="app-loading" role="status" aria-label="Loading application">
        <div className="loading-spinner" aria-hidden="true"></div>
        <span className="sr-only">Loading, please wait...</span>
      </div>
    );
  }

  if (!authenticated || !token) {
    return <Login onLogin={handleLogin} error={error} loading={loading} />;
  }

  return (
    <div className={`app ${sidebarOpen ? 'sidebar-open' : ''}`}>
      {/* Skip to main content link for keyboard navigation */}
      <a href="#main-content" className="skip-link">
        Skip to main content
      </a>
      
      <Sidebar
        isOpen={sidebarOpen}
        onToggle={() => setSidebarOpen(!sidebarOpen)}
        labs={labs}
        currentLab={currentLab}
        onLabChange={handleLabChange}
      />
      <header className="app-header" style={{ backgroundColor: branding.primaryColor }} role="banner">
        <div className="header-left">
          <button 
            className="menu-btn" 
            onClick={() => setSidebarOpen(!sidebarOpen)}
            aria-expanded={sidebarOpen}
            aria-label={sidebarOpen ? 'Close module navigation' : 'Open module navigation'}
          >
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
          <span className="current-module" aria-live="polite">{currentLab.title}</span>
        </div>
        <div className="header-right">
          {connections.length > 1 && (
            <select
              value={selectedConnection || ''}
              onChange={(e) => selectConnection(e.target.value)}
              aria-label="Select terminal connection"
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
            aria-label={`Switch to ${theme === 'dark' ? 'light' : 'dark'} mode`}
          >
            {theme === 'dark' ? (
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
                <circle cx="12" cy="12" r="5"/>
                <path d="M12 1v2M12 21v2M4.22 4.22l1.42 1.42M18.36 18.36l1.42 1.42M1 12h2M21 12h2M4.22 19.78l1.42-1.42M18.36 5.64l1.42-1.42"/>
              </svg>
            ) : (
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
                <path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>
              </svg>
            )}
          </button>
          <span className="connection-status" role="status" aria-live="polite">● Connected</span>
          <button 
            className="logout-btn" 
            onClick={handleLogout}
            aria-label="Log out of the application"
          >
            Logout
          </button>
        </div>
      </header>

      <main id="main-content" className="app-main" role="main" aria-label="Lab workspace">
        <SplitPane
          left={
            labsLoading ? (
              <LabLoadingSkeleton />
            ) : (
              <ErrorBoundary>
                <LabPanel
                  lab={currentLab}
                  currentTaskIndex={currentTaskIndex}
                  onTaskChange={handleTaskChange}
                  onValidate={handleValidate}
                  validationState={validationState}
                  taskValidations={taskValidations}
                />
              </ErrorBoundary>
            )
          }
          right={
            <ErrorBoundary>
              <div className="terminal-wrapper" role="region" aria-label="Terminal">
                {selectedConnection && (
                  <Terminal connectionId={selectedConnection} token={token} />
                )}
              </div>
            </ErrorBoundary>
          }
          defaultLeftWidth={50}
        />
      </main>

      <footer className="app-footer" role="contentinfo">
        <span>Lab: {currentLab.title}</span>
        <span>Estimated time: {currentLab.estimatedMinutes} minutes</span>
        <span>Task {currentTaskIndex + 1} of {currentLab.tasks.length}</span>
      </footer>
    </div>
  );
}

function App() {
  // Apply branding styles on mount
  useEffect(() => {
    applyBrandingStyles(branding);
  }, []);

  return (
    <ThemeProvider>
      <AuthProvider>
        <AppContent />
      </AuthProvider>
    </ThemeProvider>
  );
}

export default App;
