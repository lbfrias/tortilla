import { render, screen } from '@testing-library/react';
import { describe, it, expect } from 'vitest';
import { LoadingScreen } from '../../src/components/LoadingScreen';

describe('LoadingScreen', () => {
  it('renders default loading message', () => {
    render(<LoadingScreen />);
    expect(screen.getByText('Loading...')).toBeInTheDocument();
  });

  it('renders custom loading message', () => {
    render(<LoadingScreen message="Connecting to server..." />);
    expect(screen.getByText('Connecting to server...')).toBeInTheDocument();
  });

  it('renders submessage when provided', () => {
    render(<LoadingScreen message="Loading" submessage="Please wait" />);
    expect(screen.getByText('Loading')).toBeInTheDocument();
    expect(screen.getByText('Please wait')).toBeInTheDocument();
  });

  it('does not render submessage when not provided', () => {
    const { container } = render(<LoadingScreen message="Loading" />);
    expect(container.querySelector('.loading-submessage')).not.toBeInTheDocument();
  });

  it('renders loading spinner', () => {
    const { container } = render(<LoadingScreen />);
    expect(container.querySelector('.loading-spinner')).toBeInTheDocument();
  });

  it('renders loading logo/icon', () => {
    const { container } = render(<LoadingScreen />);
    expect(container.querySelector('.loading-logo')).toBeInTheDocument();
    expect(container.querySelector('svg')).toBeInTheDocument();
  });

  it('has loading-screen container class', () => {
    const { container } = render(<LoadingScreen />);
    expect(container.querySelector('.loading-screen')).toBeInTheDocument();
  });
});
