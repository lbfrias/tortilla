import { useEffect, useRef, useState } from 'react';
import Guacamole from 'guacamole-common-js';
import {
  TERMINAL_SCALE,
  TERMINAL_DEFAULT_WIDTH,
  TERMINAL_RESIZE_DEBOUNCE_MS,
} from '../constants';

interface TerminalProps {
  connectionId: string;
  token: string;
}

interface ContextMenu {
  x: number;
  y: number;
}

export function Terminal({ connectionId, token }: TerminalProps) {
  const displayRef = useRef<HTMLDivElement>(null);
  const clientRef = useRef<Guacamole.Client | null>(null);
  const displayElementRef = useRef<HTMLElement | null>(null);
  const [status, setStatus] = useState<string>('Connecting...');
  const [error, setError] = useState<string | null>(null);
  const [contextMenu, setContextMenu] = useState<ContextMenu | null>(null);
  const terminalClipboardRef = useRef<string>('');

  const refocusTerminal = () => {
    if (displayElementRef.current) {
      displayElementRef.current.focus();
    }
  };

  // Paste function accessible from component
  const pasteToTerminal = async () => {
    const client = clientRef.current;
    if (!client) return;
    
    try {
      const text = await navigator.clipboard.readText();
      if (text) {
        for (const char of text) {
          const code = char.charCodeAt(0);
          if (char === '\n' || char === '\r') {
            client.sendKeyEvent(1, 0xFF0D);
            client.sendKeyEvent(0, 0xFF0D);
          } else {
            client.sendKeyEvent(1, code);
            client.sendKeyEvent(0, code);
          }
        }
      }
    } catch (err) {
      console.error('Clipboard access denied:', err);
    }
    setContextMenu(null);
    refocusTerminal();
  };

  const copyFromTerminal = async () => {
    if (terminalClipboardRef.current) {
      await navigator.clipboard.writeText(terminalClipboardRef.current);
    }
    setContextMenu(null);
    refocusTerminal();
  };

  useEffect(() => {
    if (!displayRef.current || !connectionId || !token) return;
    const tunnel = new Guacamole.WebSocketTunnel('/guacamole/websocket-tunnel');
    const client = new Guacamole.Client(tunnel);
    clientRef.current = client;
    const display = client.getDisplay();
    const displayElement = display.getElement();
    displayElementRef.current = displayElement;
    displayRef.current.innerHTML = '';
    displayRef.current.appendChild(displayElement);
    
    // Calculate scale based on devicePixelRatio
    // Calibrated from: dpr=1 → 0.75, dpr=2 → 0.4
    const dpr = window.devicePixelRatio || 1;
    const SCALE = Math.min(
      TERMINAL_SCALE.MAX,
      Math.max(TERMINAL_SCALE.MIN, TERMINAL_SCALE.BASE - TERMINAL_SCALE.DPR_FACTOR * dpr)
    );
    
    client.onstatechange = (state: number) => {
      switch (state) {
        case 0:
          setStatus('Idle');
          break;
        case 1:
          setStatus('Connecting...');
          break;
        case 2:
          setStatus('Waiting...');
          break;
        case 3:
          setStatus('Connected');
          setError(null);
          display.scale(SCALE);
          break;
        case 4:
          setStatus('Disconnecting...');
          break;
        case 5:
          setStatus('Disconnected');
          break;
      }
    };
    client.onerror = (error: Guacamole.Status) => {
      setError(`Error: ${error.message || 'Connection failed'}`);
      setStatus('Error');
    };
    
    // Store terminal clipboard content from selections
    client.onclipboard = (stream: Guacamole.InputStream, mimetype: string) => {
      if (mimetype === 'text/plain') {
        const reader = new Guacamole.StringReader(stream);
        let content = '';
        reader.ontext = (text: string) => {
          content += text;
        };
        reader.onend = () => {
          terminalClipboardRef.current = content;
        };
      }
    };
    
    // Simple keyboard - just send all keys to terminal
    const keyboard = new Guacamole.Keyboard(displayElement);
    keyboard.onkeydown = (keysym: number) => {
      client.sendKeyEvent(1, keysym);
    };
    keyboard.onkeyup = (keysym: number) => {
      client.sendKeyEvent(0, keysym);
    };
    
    // Make terminal focusable for keyboard
    displayElement.tabIndex = 0;
    displayElement.style.outline = 'none';
    
    // Handle right-click for context menu
    const handleRightClick = (e: MouseEvent) => {
      e.preventDefault();
      e.stopPropagation();
      // Dispatch custom event to show context menu
      const customEvent = new CustomEvent('terminal-contextmenu', {
        detail: { x: e.clientX, y: e.clientY }
      });
      window.dispatchEvent(customEvent);
    };
    displayElement.addEventListener('contextmenu', handleRightClick);
    
    const mouse = new Guacamole.Mouse(displayElement);
    mouse.onmousedown =
      mouse.onmouseup =
      mouse.onmousemove =
        (mouseState: Guacamole.Mouse.State) => {
          // Ignore right-click (button 2)
          if (mouseState.right) return;
          
          const scaledState = {
            ...mouseState,
            x: mouseState.x / SCALE,
            y: mouseState.y / SCALE,
          };
          client.sendMouseState(scaledState);
        };
    
    // Handle resize with debouncing
    let resizeTimeout: number | null = null;
    const handleResize = () => {
      if (resizeTimeout) {
        clearTimeout(resizeTimeout);
      }
      resizeTimeout = window.setTimeout(() => {
        if (!displayRef.current) return;
        const width = Math.floor(displayRef.current.clientWidth / SCALE);
        const height = Math.floor(displayRef.current.clientHeight / SCALE);
        client.sendSize(width, height);
      }, TERMINAL_RESIZE_DEBOUNCE_MS);
    };
    
    const resizeObserver = new ResizeObserver(() => {
      handleResize();
    });
    resizeObserver.observe(displayRef.current);
    window.addEventListener('resize', handleResize);
    
    const connectionParams = new URLSearchParams({
      token: token,
      GUAC_DATA_SOURCE: 'postgresql',
      GUAC_ID: connectionId,
      GUAC_TYPE: 'c',
      GUAC_WIDTH: String(Math.floor((displayRef.current.clientWidth || TERMINAL_DEFAULT_WIDTH) / SCALE)),
      GUAC_HEIGHT: String(Math.floor((displayRef.current.clientHeight || TERMINAL_DEFAULT_WIDTH * 0.75) / SCALE)),
      GUAC_DPI: String(window.devicePixelRatio * 96),
    });
    client.connect(connectionParams.toString());
    
    return () => {
      resizeObserver.disconnect();
      window.removeEventListener('resize', handleResize);
      if (resizeTimeout) clearTimeout(resizeTimeout);
      displayElement.removeEventListener('contextmenu', handleRightClick);
      keyboard.onkeydown = null;
      keyboard.onkeyup = null;
      mouse.onmousedown = null;
      mouse.onmouseup = null;
      mouse.onmousemove = null;
      client.disconnect();
    };
  }, [connectionId, token]);

  // Listen for custom context menu event from display element
  useEffect(() => {
    const handleTerminalContextMenu = (e: CustomEvent) => {
      setContextMenu({ x: e.detail.x, y: e.detail.y });
    };
    window.addEventListener('terminal-contextmenu', handleTerminalContextMenu as EventListener);
    return () => {
      window.removeEventListener('terminal-contextmenu', handleTerminalContextMenu as EventListener);
    };
  }, []);

  const closeContextMenu = () => {
    setContextMenu(null);
    refocusTerminal();
  };

  return (
    <div className="terminal-container" onClick={closeContextMenu}>
      <div className="terminal-status">
        Status: {status}
        {error && <span className="terminal-error"> - {error}</span>}
      </div>
      <div
        ref={displayRef}
        className="terminal-display"
        style={{
          width: '100%',
          height: 'calc(100% - 30px)',
          overflow: 'hidden',
        }}
      />
      {contextMenu && (
        <div 
          className="terminal-context-menu"
          style={{ 
            position: 'fixed', 
            top: contextMenu.y, 
            left: contextMenu.x,
            backgroundColor: 'var(--color-bg-secondary, #1a1a2e)',
            border: '1px solid var(--color-border, #333)',
            borderRadius: '4px',
            boxShadow: '0 2px 10px rgba(0,0,0,0.3)',
            zIndex: 1000,
            minWidth: '120px',
          }}
        >
          <button
            onClick={copyFromTerminal}
            style={{
              display: 'block',
              width: '100%',
              padding: '8px 16px',
              border: 'none',
              background: 'none',
              color: 'var(--color-text-primary, #eee)',
              textAlign: 'left',
              cursor: 'pointer',
              fontSize: '14px',
            }}
            onMouseEnter={(e) => e.currentTarget.style.backgroundColor = 'var(--color-accent, #FF6200)'}
            onMouseLeave={(e) => e.currentTarget.style.backgroundColor = 'transparent'}
          >
            📋 Copy
          </button>
          <button
            onClick={pasteToTerminal}
            style={{
              display: 'block',
              width: '100%',
              padding: '8px 16px',
              border: 'none',
              background: 'none',
              color: 'var(--color-text-primary, #eee)',
              textAlign: 'left',
              cursor: 'pointer',
              fontSize: '14px',
            }}
            onMouseEnter={(e) => e.currentTarget.style.backgroundColor = 'var(--color-accent, #FF6200)'}
            onMouseLeave={(e) => e.currentTarget.style.backgroundColor = 'transparent'}
          >
            📥 Paste
          </button>
        </div>
      )}
    </div>
  );
}
