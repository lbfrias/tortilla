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
  return (
    <>
      {/* Sidebar */}
      <aside className={`sidebar ${isOpen ? 'open' : ''}`}>
        <div className="sidebar-header">
          <h2>Modules</h2>
          <button className="sidebar-close" onClick={onToggle}>×</button>
        </div>
        <nav className="sidebar-nav">
          {labs.map((lab, index) => (
            <button
              key={lab.id}
              className={`sidebar-item ${currentLab.id === lab.id ? 'active' : ''}`}
              onClick={() => onLabChange(lab.id)}
            >
              <span className="sidebar-item-number">{index + 1}</span>
              <div className="sidebar-item-content">
                <span className="sidebar-item-title">{lab.title}</span>
                <span className="sidebar-item-meta">
                  {lab.tasks.length} tasks • {lab.estimatedMinutes} min
                </span>
              </div>
            </button>
          ))}
        </nav>
      </aside>
    </>
  );
}
