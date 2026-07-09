/**
 * Application-wide constants
 * Centralized to avoid magic numbers throughout the codebase
 */

// =============================================================================
// Session & Authentication
// =============================================================================
export const SESSION_MAX_AGE_MS = 60 * 60 * 1000; // 1 hour

// =============================================================================
// Terminal Scaling
// =============================================================================
// Calibrated formula: dpr=1 → 0.75, dpr=2 → 0.4
// SCALE = clamp(1.1 - 0.35 * dpr, MIN, MAX)
export const TERMINAL_SCALE = {
  MIN: 0.3,
  MAX: 0.9,
  BASE: 1.1,
  DPR_FACTOR: 0.35,
};

// Default terminal dimensions when container size is unknown
export const TERMINAL_DEFAULT_WIDTH = 1024;
export const TERMINAL_DEFAULT_HEIGHT = 768;

// Debounce delay for terminal resize events (ms)
export const TERMINAL_RESIZE_DEBOUNCE_MS = 100;

// =============================================================================
// Layout
// =============================================================================
// Default split pane widths (percentage)
export const SPLIT_PANE_DEFAULT_LEFT_WIDTH = 50;
export const SPLIT_PANE_MIN_LEFT_WIDTH = 200;  // pixels
export const SPLIT_PANE_MIN_RIGHT_WIDTH = 300; // pixels

// =============================================================================
// Validation
// =============================================================================
// Mock validation delay for demo/testing (ms)
export const MOCK_VALIDATION_DELAY_MS = 1500;

// Mock validation pass rate (0-1)
export const MOCK_VALIDATION_PASS_RATE = 0.7;

// =============================================================================
// LocalStorage Keys
// =============================================================================
export const STORAGE_KEYS = {
  LAB_PROGRESS: 'lab_progress',
  GUACAMOLE_SESSION: 'guacamole_session',
  THEME: 'theme',
};
