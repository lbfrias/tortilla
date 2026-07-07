import { render, screen, act } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { Toast, ToastType } from '../../src/components/Toast';

describe('Toast', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('renders with message', () => {
    render(<Toast message="Test message" type="info" onClose={() => {}} />);
    expect(screen.getByText('Test message')).toBeInTheDocument();
  });

  it('renders success toast with checkmark icon', () => {
    render(<Toast message="Success!" type="success" onClose={() => {}} />);
    expect(screen.getByText('✓')).toBeInTheDocument();
    expect(screen.getByText('Success!')).toBeInTheDocument();
  });

  it('renders error toast with X icon', () => {
    render(<Toast message="Error!" type="error" onClose={() => {}} />);
    expect(screen.getByText('✕')).toBeInTheDocument();
    expect(screen.getByText('Error!')).toBeInTheDocument();
  });

  it('renders info toast with info icon', () => {
    render(<Toast message="Info!" type="info" onClose={() => {}} />);
    expect(screen.getByText('ℹ')).toBeInTheDocument();
    expect(screen.getByText('Info!')).toBeInTheDocument();
  });

  it('renders warning toast with warning icon', () => {
    render(<Toast message="Warning!" type="warning" onClose={() => {}} />);
    expect(screen.getByText('⚠')).toBeInTheDocument();
    expect(screen.getByText('Warning!')).toBeInTheDocument();
  });

  it('applies correct CSS class for each toast type', () => {
    const types: ToastType[] = ['success', 'error', 'info', 'warning'];
    
    for (const type of types) {
      const { container, unmount } = render(
        <Toast message="Test" type={type} onClose={() => {}} />
      );
      expect(container.querySelector(`.toast-${type}`)).toBeInTheDocument();
      unmount();
    }
  });

  it('auto-dismisses after duration', () => {
    const onClose = vi.fn();
    render(<Toast message="Test" type="info" duration={5000} onClose={onClose} />);

    expect(onClose).not.toHaveBeenCalled();

    // Advance to trigger exit animation
    act(() => {
      vi.advanceTimersByTime(5000);
    });

    // Advance past the 300ms exit animation delay
    act(() => {
      vi.advanceTimersByTime(300);
    });

    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('uses default duration of 5000ms', () => {
    const onClose = vi.fn();
    render(<Toast message="Test" type="info" onClose={onClose} />);

    act(() => {
      vi.advanceTimersByTime(4999);
    });
    expect(onClose).not.toHaveBeenCalled();

    act(() => {
      vi.advanceTimersByTime(1);
    });
    act(() => {
      vi.advanceTimersByTime(300);
    });

    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('calls onClose when close button is clicked', async () => {
    vi.useRealTimers();
    const user = userEvent.setup();
    const onClose = vi.fn();
    
    render(<Toast message="Test" type="info" onClose={onClose} />);
    
    const closeButton = screen.getByRole('button', { name: '×' });
    await user.click(closeButton);

    // Wait for the 300ms exit animation
    await new Promise(resolve => setTimeout(resolve, 350));

    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('adds toast-exit class when exiting', async () => {
    const { container } = render(
      <Toast message="Test" type="info" duration={1000} onClose={() => {}} />
    );

    expect(container.querySelector('.toast-exit')).not.toBeInTheDocument();

    act(() => {
      vi.advanceTimersByTime(1000);
    });

    expect(container.querySelector('.toast-exit')).toBeInTheDocument();
  });
});
