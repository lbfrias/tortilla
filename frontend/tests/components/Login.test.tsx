import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, it, expect, vi } from 'vitest';
import { Login } from '../../src/components/Login';

// Mock the branding config
vi.mock('../../src/config', () => ({
  branding: {
    appName: 'Test Lab',
  },
}));

describe('Login', () => {
  const defaultProps = {
    onLogin: vi.fn(),
    error: null,
    loading: false,
  };

  it('renders login form', () => {
    render(<Login {...defaultProps} />);

    expect(screen.getByText('Test Lab')).toBeInTheDocument();
    expect(screen.getByText('Sign in to access your lab')).toBeInTheDocument();
    expect(screen.getByLabelText(/username/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/password/i)).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /sign in/i })).toBeInTheDocument();
  });

  it('handles form submission', async () => {
    const user = userEvent.setup();
    const onLogin = vi.fn().mockResolvedValue(undefined);
    
    render(<Login {...defaultProps} onLogin={onLogin} />);

    await user.type(screen.getByLabelText(/username/i), 'testuser');
    await user.type(screen.getByLabelText(/password/i), 'testpass');
    await user.click(screen.getByRole('button', { name: /sign in/i }));

    expect(onLogin).toHaveBeenCalledWith('testuser', 'testpass');
  });

  it('shows validation errors', () => {
    render(<Login {...defaultProps} error="Invalid credentials" />);

    expect(screen.getByText('Invalid credentials')).toBeInTheDocument();
  });

  it('disables form inputs when loading', () => {
    render(<Login {...defaultProps} loading={true} />);

    expect(screen.getByLabelText(/username/i)).toBeDisabled();
    expect(screen.getByLabelText(/password/i)).toBeDisabled();
  });

  it('shows loading state on button', () => {
    render(<Login {...defaultProps} loading={true} />);

    expect(screen.getByRole('button', { name: /signing in/i })).toBeInTheDocument();
  });

  it('disables submit button when fields are empty', () => {
    render(<Login {...defaultProps} />);

    expect(screen.getByRole('button', { name: /sign in/i })).toBeDisabled();
  });

  it('enables submit button when fields are filled', async () => {
    const user = userEvent.setup();
    render(<Login {...defaultProps} />);

    await user.type(screen.getByLabelText(/username/i), 'user');
    await user.type(screen.getByLabelText(/password/i), 'pass');

    expect(screen.getByRole('button', { name: /sign in/i })).toBeEnabled();
  });

  it('disables submit button when loading even with fields filled', async () => {
    const user = userEvent.setup();
    const { rerender } = render(<Login {...defaultProps} />);

    await user.type(screen.getByLabelText(/username/i), 'user');
    await user.type(screen.getByLabelText(/password/i), 'pass');

    rerender(<Login {...defaultProps} loading={true} />);

    expect(screen.getByRole('button', { name: /signing in/i })).toBeDisabled();
  });

  it('requires username field', () => {
    render(<Login {...defaultProps} />);
    
    const usernameInput = screen.getByLabelText(/username/i);
    expect(usernameInput).toBeRequired();
  });

  it('requires password field', () => {
    render(<Login {...defaultProps} />);
    
    const passwordInput = screen.getByLabelText(/password/i);
    expect(passwordInput).toBeRequired();
  });

  it('password field has type password', () => {
    render(<Login {...defaultProps} />);
    
    const passwordInput = screen.getByLabelText(/password/i);
    expect(passwordInput).toHaveAttribute('type', 'password');
  });

  it('username field has autoFocus', () => {
    render(<Login {...defaultProps} />);
    
    const usernameInput = screen.getByLabelText(/username/i);
    // React uses autoFocus (camelCase) which gets rendered, check document.activeElement or autofocus presence
    expect(usernameInput).toHaveFocus();
  });
});
