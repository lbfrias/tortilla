import { useEffect, useRef } from 'react';
import { Lab } from '../content/labs';
import './Sidebar.css';

interface SidebarProps {
  isOpen: boolean;
  onToggle: () => void;
  labs: Lab[];
  currentLab: Lab;
  onLabChange: (labId: string) => void;
}

export function Sidebar({ isOpen, onToggle, labs, currentLab, onLabChange }: SidebarProps) {
  const closeButtonRef = useRef<HTMLButtonElement>(null);
  const sidebarRef = useRef<HTMLElement>(null);

  // Focus management: focus close button when sidebar opens
  useEffect(() => {
    if (isOpen && closeButtonRef.current) {
      closeButtonRef.current.focus();
    }
  }, [isOpen]);

  // Keyboard navigation: close on Escape
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (isOpen && e.key === 'Escape') {
        onToggle();
      }
    };
    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, onToggle]);

  return (
    <>
      {/* Sidebar */}
      <aside 
        ref={sidebarRef}
        className={`sidebar ${isOpen ? 'open' : ''}`}
        role="complementary"
        aria-label="Module navigation"
        aria-hidden={!isOpen}
      >
        <div className="sidebar-header">
          <h2 id="sidebar-title">Modules</h2>
          <button 
            ref={closeButtonRef}
            className="sidebar-close" 
            onClick={onToggle}
            aria-label="Close module navigation"
            tabIndex={isOpen ? 0 : -1}
          >
            ×
          </button>
        </div>
        <nav 
          className="sidebar-nav" 
          role="navigation" 
          aria-labelledby="sidebar-title"
        >
          {labs.map((lab, index) => {
            const isActive = currentLab.id === lab.id;
            return (
              <button
                key={lab.id}
                className={`sidebar-item ${isActive ? 'active' : ''}`}
                onClick={() => onLabChange(lab.id)}
                aria-current={isActive ? 'true' : undefined}
                aria-label={`Module ${index + 1}: ${lab.title}, ${lab.tasks.length} tasks, ${lab.estimatedMinutes} minutes${isActive ? ', currently selected' : ''}`}
                tabIndex={isOpen ? 0 : -1}
              >
                <span className="sidebar-item-number" aria-hidden="true">{index + 1}</span>
                <div className="sidebar-item-content">
                  <span className="sidebar-item-title">{lab.title}</span>
                  <span className="sidebar-item-meta">
                    {lab.tasks.length} tasks • {lab.estimatedMinutes} min
                  </span>
                </div>
              </button>
            );
          })}
        </nav>
      </aside>
    </>
  );
}
