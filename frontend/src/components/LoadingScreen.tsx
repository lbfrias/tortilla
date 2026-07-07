import './LoadingScreen.css';

interface LoadingScreenProps {
  message?: string;
  submessage?: string;
}

export function LoadingScreen({ message = 'Loading...', submessage }: LoadingScreenProps) {
  return (
    <div className="loading-screen">
      <div className="loading-content">
        <div className="loading-logo">
          {/* Simple clock/loading icon */}
          <svg viewBox="0 0 48 48" width="64" height="64" fill="none">
            <circle cx="24" cy="24" r="20" stroke="var(--color-accent)" strokeWidth="3" fill="none" />
            <path d="M24 12 L24 24 L32 28" stroke="var(--color-accent)" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />
          </svg>
        </div>
        <div className="loading-spinner" />
        <p className="loading-message">{message}</p>
        {submessage && <p className="loading-submessage">{submessage}</p>}
      </div>
    </div>
  );
}
