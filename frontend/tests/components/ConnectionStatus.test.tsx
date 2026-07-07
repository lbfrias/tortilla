import { render, screen, act } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { ConnectionStatus } from '../../src/components/ConnectionStatus';

describe('ConnectionStatus', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('shows connected state', () => {
    render(<ConnectionStatus status="connected" />);
    expect(screen.getByText('Connected')).toBeInTheDocument();
  });

  it('shows disconnected state', () => {
    render(<ConnectionStatus status="disconnected" />);
    expect(screen.getByText('Disconnected')).toBeInTheDocument();
  });

  it('shows connecting state', () => {
    render(<ConnectionStatus status="connecting" />);
    expect(screen.getByText('Connecting')).toBeInTheDocument();
  });

  it('shows error state', () => {
    render(<ConnectionStatus status="error" />);
    expect(screen.getByText('Connection Error')).toBeInTheDocument();
  });

  it('applies pulse animation for connecting state', () => {
    const { container } = render(<ConnectionStatus status="connecting" />);
    const dot = container.querySelector('.status-dot');
    expect(dot).toHaveClass('pulse');
  });

  it('does not pulse for connected state', () => {
    const { container } = render(<ConnectionStatus status="connected" />);
    const dot = container.querySelector('.status-dot');
    expect(dot).not.toHaveClass('pulse');
  });

  it('does not show reconnect button initially for disconnected', () => {
    render(<ConnectionStatus status="disconnected" onReconnect={() => {}} />);
    expect(screen.queryByRole('button', { name: /reconnect/i })).not.toBeInTheDocument();
  });

  it('shows reconnect button after 2 seconds when disconnected', () => {
    render(<ConnectionStatus status="disconnected" onReconnect={() => {}} />);

    act(() => {
      vi.advanceTimersByTime(2000);
    });

    expect(screen.getByRole('button', { name: /reconnect/i })).toBeInTheDocument();
  });

  it('shows reconnect button after 2 seconds when error', () => {
    render(<ConnectionStatus status="error" onReconnect={() => {}} />);

    act(() => {
      vi.advanceTimersByTime(2000);
    });

    expect(screen.getByRole('button', { name: /reconnect/i })).toBeInTheDocument();
  });

  it('calls onReconnect when button is clicked', async () => {
    vi.useRealTimers();
    const user = userEvent.setup();
    const onReconnect = vi.fn();
    
    render(
      <ConnectionStatus status="disconnected" onReconnect={onReconnect} />
    );

    // Wait for reconnect button to appear
    await act(async () => {
      await new Promise(resolve => setTimeout(resolve, 2100));
    });

    const button = screen.getByRole('button', { name: /reconnect/i });
    await user.click(button);

    expect(onReconnect).toHaveBeenCalledTimes(1);
  });

  it('does not show reconnect button without onReconnect handler', () => {
    render(<ConnectionStatus status="disconnected" />);

    act(() => {
      vi.advanceTimersByTime(2000);
    });

    expect(screen.queryByRole('button', { name: /reconnect/i })).not.toBeInTheDocument();
  });

  it('hides reconnect button when status changes to connected', () => {
    const { rerender } = render(
      <ConnectionStatus status="disconnected" onReconnect={() => {}} />
    );

    act(() => {
      vi.advanceTimersByTime(2000);
    });

    expect(screen.getByRole('button', { name: /reconnect/i })).toBeInTheDocument();

    rerender(<ConnectionStatus status="connected" onReconnect={() => {}} />);

    expect(screen.queryByRole('button', { name: /reconnect/i })).not.toBeInTheDocument();
  });

  it('applies correct color styles for each status', () => {
    const { container, rerender } = render(<ConnectionStatus status="connected" />);
    let dot = container.querySelector('.status-dot') as HTMLElement;
    expect(dot.style.backgroundColor).toBe('rgb(34, 197, 94)'); // #22c55e

    rerender(<ConnectionStatus status="connecting" />);
    dot = container.querySelector('.status-dot') as HTMLElement;
    expect(dot.style.backgroundColor).toBe('rgb(255, 225, 0)'); // #FFE100

    rerender(<ConnectionStatus status="disconnected" />);
    dot = container.querySelector('.status-dot') as HTMLElement;
    expect(dot.style.backgroundColor).toBe('rgb(166, 159, 152)'); // #A69F98

    rerender(<ConnectionStatus status="error" />);
    dot = container.querySelector('.status-dot') as HTMLElement;
    expect(dot.style.backgroundColor).toBe('rgb(212, 1, 153)'); // #D40199
  });
});
