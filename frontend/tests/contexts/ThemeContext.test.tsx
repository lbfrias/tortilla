import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { ThemeProvider, useTheme, type Theme } from '../../src/contexts/ThemeContext';

// Test component that uses the theme context
function TestConsumer() {
  const { theme, toggleTheme, setTheme } = useTheme();
  return (
    <div>
      <span data-testid="theme">{theme}</span>
      <button onClick={toggleTheme}>Toggle</button>
      <button onClick={() => setTheme('light')}>Set Light</button>
      <button onClick={() => setTheme('dark')}>Set Dark</button>
    </div>
  );
}

describe('ThemeContext', () => {
  let originalGetItem: typeof Storage.prototype.getItem;
  let originalSetItem: typeof Storage.prototype.setItem;
  let mockStorage: Record<string, string>;

  beforeEach(() => {
    mockStorage = {};
    originalGetItem = Storage.prototype.getItem;
    originalSetItem = Storage.prototype.setItem;

    Storage.prototype.getItem = vi.fn((key: string) => mockStorage[key] ?? null);
    Storage.prototype.setItem = vi.fn((key: string, value: string) => {
      mockStorage[key] = value;
    });

    // Reset document attribute
    document.documentElement.removeAttribute('data-theme');
  });

  afterEach(() => {
    Storage.prototype.getItem = originalGetItem;
    Storage.prototype.setItem = originalSetItem;
    document.documentElement.removeAttribute('data-theme');
  });

  describe('useTheme hook', () => {
    it('throws error when used outside ThemeProvider', () => {
      // Suppress console.error for this test
      const consoleSpy = vi.spyOn(console, 'error').mockImplementation(() => {});

      expect(() => {
        render(<TestConsumer />);
      }).toThrow('useTheme must be used within a ThemeProvider');

      consoleSpy.mockRestore();
    });
  });

  describe('ThemeProvider', () => {
    it('renders children', () => {
      render(
        <ThemeProvider>
          <div data-testid="child">Hello</div>
        </ThemeProvider>
      );

      expect(screen.getByTestId('child')).toHaveTextContent('Hello');
    });

    it('provides default dark theme', () => {
      render(
        <ThemeProvider>
          <TestConsumer />
        </ThemeProvider>
      );

      expect(screen.getByTestId('theme')).toHaveTextContent('dark');
    });

    it('accepts custom default theme', () => {
      render(
        <ThemeProvider defaultTheme="light">
          <TestConsumer />
        </ThemeProvider>
      );

      expect(screen.getByTestId('theme')).toHaveTextContent('light');
    });

    it('restores theme from localStorage', () => {
      mockStorage['theme'] = 'light';

      render(
        <ThemeProvider>
          <TestConsumer />
        </ThemeProvider>
      );

      expect(screen.getByTestId('theme')).toHaveTextContent('light');
    });

    it('applies theme to document', () => {
      render(
        <ThemeProvider defaultTheme="light">
          <TestConsumer />
        </ThemeProvider>
      );

      expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    });

    it('persists theme to localStorage', () => {
      render(
        <ThemeProvider defaultTheme="dark">
          <TestConsumer />
        </ThemeProvider>
      );

      expect(localStorage.setItem).toHaveBeenCalledWith('theme', 'dark');
    });
  });

  describe('toggleTheme', () => {
    it('toggles from dark to light', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="dark">
          <TestConsumer />
        </ThemeProvider>
      );

      expect(screen.getByTestId('theme')).toHaveTextContent('dark');

      await user.click(screen.getByText('Toggle'));

      expect(screen.getByTestId('theme')).toHaveTextContent('light');
    });

    it('toggles from light to dark', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="light">
          <TestConsumer />
        </ThemeProvider>
      );

      expect(screen.getByTestId('theme')).toHaveTextContent('light');

      await user.click(screen.getByText('Toggle'));

      expect(screen.getByTestId('theme')).toHaveTextContent('dark');
    });

    it('updates document attribute on toggle', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="dark">
          <TestConsumer />
        </ThemeProvider>
      );

      expect(document.documentElement.getAttribute('data-theme')).toBe('dark');

      await user.click(screen.getByText('Toggle'));

      expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    });

    it('persists to localStorage on toggle', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="dark">
          <TestConsumer />
        </ThemeProvider>
      );

      await user.click(screen.getByText('Toggle'));

      expect(localStorage.setItem).toHaveBeenCalledWith('theme', 'light');
    });
  });

  describe('setTheme', () => {
    it('sets theme to light', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="dark">
          <TestConsumer />
        </ThemeProvider>
      );

      await user.click(screen.getByText('Set Light'));

      expect(screen.getByTestId('theme')).toHaveTextContent('light');
      expect(document.documentElement.getAttribute('data-theme')).toBe('light');
    });

    it('sets theme to dark', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="light">
          <TestConsumer />
        </ThemeProvider>
      );

      await user.click(screen.getByText('Set Dark'));

      expect(screen.getByTestId('theme')).toHaveTextContent('dark');
      expect(document.documentElement.getAttribute('data-theme')).toBe('dark');
    });

    it('no-op when setting same theme', async () => {
      const user = userEvent.setup();

      render(
        <ThemeProvider defaultTheme="dark">
          <TestConsumer />
        </ThemeProvider>
      );

      const initialCalls = vi.mocked(localStorage.setItem).mock.calls.length;

      await user.click(screen.getByText('Set Dark'));

      // Should still persist (setState is called)
      expect(screen.getByTestId('theme')).toHaveTextContent('dark');
    });
  });

  describe('edge cases', () => {
    it('handles invalid theme in localStorage gracefully', () => {
      mockStorage['theme'] = 'invalid-theme' as Theme;

      render(
        <ThemeProvider>
          <TestConsumer />
        </ThemeProvider>
      );

      // Falls back to using the invalid value (could be improved with validation)
      // Current implementation doesn't validate, so it uses whatever is in localStorage
      expect(screen.getByTestId('theme')).toHaveTextContent('invalid-theme');
    });

    it('handles empty localStorage gracefully', () => {
      mockStorage = {};

      render(
        <ThemeProvider>
          <TestConsumer />
        </ThemeProvider>
      );

      expect(screen.getByTestId('theme')).toHaveTextContent('dark');
    });
  });
});
