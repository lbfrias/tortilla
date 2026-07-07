import { useState, useEffect } from 'react';
import './ConnectionStatus.css';

interface ConnectionStatusProps {
  status: 'connecting' | 'connected' | 'disconnected' | 'error';
  onReconnect?: () => void;
}

export function ConnectionStatus({ status, onReconnect }: ConnectionStatusProps) {
  const [showReconnect, setShowReconnect] = useState(false);

  useEffect(() => {
    if (status === 'disconnected' || status === 'error') {
      const timer = setTimeout(() => setShowReconnect(true), 2000);
      return () => clearTimeout(timer);
    }
    setShowReconnect(false);
  }, [status]);

  const statusConfig = {
    connecting: { label: 'Connecting', color: '#FFE100', pulse: true },
    connected: { label: 'Connected', color: '#22c55e', pulse: false },
    disconnected: { label: 'Disconnected', color: '#A69F98', pulse: false },
    error: { label: 'Connection Error', color: '#D40199', pulse: false },
  };

  const config = statusConfig[status];

  return (
    <div className="connection-status">
      <span
        className={`status-dot ${config.pulse ? 'pulse' : ''}`}
        style={{ backgroundColor: config.color }}
      />
      <span className="status-label">{config.label}</span>
      {showReconnect && onReconnect && (
        <button className="reconnect-button" onClick={onReconnect}>
          Reconnect
        </button>
      )}
    </div>
  );
}
