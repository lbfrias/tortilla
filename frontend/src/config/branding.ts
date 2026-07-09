/**
 * Branding Configuration
 * 
 * This file centralizes all branding-related configuration.
 * Override these values via environment variables (VITE_*) or by editing defaults.
 * 
 * Environment Variables:
 * - VITE_APP_NAME: Application title (default: "Tortilla")
 * - VITE_ORG_NAME: Organization name (default: "Lab")
 * - VITE_PRIMARY_COLOR: Primary brand color (default: "#0891B2")
 * - VITE_SECONDARY_COLOR: Secondary brand color (default: "#8B5CF6")
 * - VITE_LOGO_URL: URL to logo image (default: "/images/logo.svg")
 * - VITE_LOGO_WHITE_URL: URL to white/inverted logo (default: "/images/logo-white.svg")
 * - VITE_FAVICON_URL: URL to favicon (default: "/favicon.ico")
 * - VITE_FONT_DISPLAY: Display font family (default: system fonts)
 * - VITE_FONT_BODY: Body font family (default: system fonts)
 * - VITE_FONT_MONO: Monospace font family for code/terminal (default: "JetBrains Mono", "Fira Code")
 */

export interface BrandingConfig {
  // App Identity
  appName: string;
  orgName: string;
  
  // Colors (hex values)
  primaryColor: string;
  primaryColorHover: string;
  secondaryColor: string;
  
  // Semantic colors (can be customized per brand)
  successColor: string;
  successColorDark: string;
  warningColor: string;
  errorColor: string;
  infoColor: string;
  
  // Logo URLs
  logoUrl: string;
  logoWhiteUrl: string;
  faviconUrl: string;
  
  // Typography
  fontDisplay: string;
  fontBody: string;
  fontMono: string;
  
  // Custom CSS (for @font-face declarations, etc.)
  customCssUrl: string | null;
  
  // Feature flags
  showOrgLogo: boolean;
}

// Fallback font stacks
const FALLBACK_SANS = 'Arial, Helvetica, sans-serif';
const FALLBACK_MONO = 'Consolas, "Courier New", monospace';

// System font stacks (default when no custom font specified)
const SYSTEM_FONT_DISPLAY = `-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, ${FALLBACK_SANS}`;
const SYSTEM_FONT_BODY = `-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, ${FALLBACK_SANS}`;
const SYSTEM_FONT_MONO = `"JetBrains Mono", "Fira Code", ${FALLBACK_MONO}`;

/**
 * Add fallback fonts if not already present
 */
function withFallback(font: string, fallback: string): string {
  // If font already contains fallbacks (has comma), use as-is
  if (font.includes(',')) return font;
  // Otherwise, add fallback
  return `"${font}", ${fallback}`;
}

/**
 * Darken a hex color by a percentage
 */
function darkenColor(hex: string, percent: number): string {
  const num = parseInt(hex.replace('#', ''), 16);
  const amt = Math.round(2.55 * percent);
  const R = Math.max(0, (num >> 16) - amt);
  const G = Math.max(0, ((num >> 8) & 0x00FF) - amt);
  const B = Math.max(0, (num & 0x0000FF) - amt);
  return `#${(0x1000000 + R * 0x10000 + G * 0x100 + B).toString(16).slice(1)}`;
}

/**
 * Get branding configuration from environment variables with defaults
 */
function loadBrandingConfig(): BrandingConfig {
  const primaryColor = import.meta.env.VITE_PRIMARY_COLOR || '#0891B2';
  
  return {
    // App Identity
    appName: import.meta.env.VITE_APP_NAME || 'Tortilla',
    orgName: import.meta.env.VITE_ORG_NAME || '',
    
    // Colors
    primaryColor,
    primaryColorHover: import.meta.env.VITE_PRIMARY_COLOR_HOVER || darkenColor(primaryColor, 10),
    secondaryColor: import.meta.env.VITE_SECONDARY_COLOR || '#8B5CF6',
    
    // Semantic colors
    successColor: import.meta.env.VITE_SUCCESS_COLOR || '#65FF39',
    successColorDark: import.meta.env.VITE_SUCCESS_COLOR_DARK || '#1E8700',
    warningColor: import.meta.env.VITE_WARNING_COLOR || '#FFE100',
    errorColor: import.meta.env.VITE_ERROR_COLOR || '#CE2323',
    infoColor: import.meta.env.VITE_INFO_COLOR || '#89D6FD',
    
    // Logos (empty string = use taco emoji fallback)
    logoUrl: import.meta.env.VITE_LOGO_URL || '',
    logoWhiteUrl: import.meta.env.VITE_LOGO_WHITE_URL || '',
    faviconUrl: import.meta.env.VITE_FAVICON_URL || '',
    
    // Typography (add fallbacks to custom fonts automatically)
    fontDisplay: import.meta.env.VITE_FONT_DISPLAY 
      ? withFallback(import.meta.env.VITE_FONT_DISPLAY, FALLBACK_SANS)
      : SYSTEM_FONT_DISPLAY,
    fontBody: import.meta.env.VITE_FONT_BODY
      ? withFallback(import.meta.env.VITE_FONT_BODY, FALLBACK_SANS)
      : SYSTEM_FONT_BODY,
    fontMono: import.meta.env.VITE_FONT_MONO
      ? withFallback(import.meta.env.VITE_FONT_MONO, FALLBACK_MONO)
      : SYSTEM_FONT_MONO,
    
    // Feature flags
    showOrgLogo: import.meta.env.VITE_SHOW_ORG_LOGO !== 'false',
    
    // Custom CSS URL (for @font-face declarations)
    customCssUrl: import.meta.env.VITE_CUSTOM_CSS || null,
  };
}

/**
 * Apply branding CSS variables to the document root
 */
export function applyBrandingStyles(config: BrandingConfig): void {
  const root = document.documentElement;
  
  // Load custom CSS (for @font-face declarations)
  if (config.customCssUrl) {
    loadCustomCss(config.customCssUrl);
  }
  
  // Primary brand colors
  root.style.setProperty('--color-brand-primary', config.primaryColor);
  root.style.setProperty('--color-accent', config.primaryColor);
  root.style.setProperty('--color-accent-hover', config.primaryColorHover);
  root.style.setProperty('--color-secondary', config.secondaryColor);
  
  // Semantic colors
  root.style.setProperty('--color-success', config.successColor);
  root.style.setProperty('--color-success-dark', config.successColorDark);
  root.style.setProperty('--color-warning', config.warningColor);
  root.style.setProperty('--color-error', config.errorColor);
  root.style.setProperty('--color-info', config.infoColor);
  
  // Typography
  root.style.setProperty('--font-display', config.fontDisplay);
  root.style.setProperty('--font-body', config.fontBody);
  root.style.setProperty('--font-mono', config.fontMono);
  
  // RGB values for CSS rgba() usage
  const primaryRgb = hexToRgb(config.primaryColor);
  const secondaryRgb = hexToRgb(config.secondaryColor);
  const successRgb = hexToRgb(config.successColor);
  const warningRgb = hexToRgb(config.warningColor);
  const errorRgb = hexToRgb(config.errorColor);
  const infoRgb = hexToRgb(config.infoColor);
  
  // Set RGB variables for use with rgba()
  if (primaryRgb) {
    root.style.setProperty('--color-accent-rgb', primaryRgb);
  }
  if (secondaryRgb) {
    root.style.setProperty('--color-secondary-rgb', secondaryRgb);
  }
  if (successRgb) {
    root.style.setProperty('--color-success-rgb', successRgb);
  }
  if (warningRgb) {
    root.style.setProperty('--color-warning-rgb', warningRgb);
  }
  if (errorRgb) {
    root.style.setProperty('--color-error-rgb', errorRgb);
  }
  if (infoRgb) {
    root.style.setProperty('--color-info-rgb', infoRgb);
  }
  
  // Glow effects using primary color
  if (primaryRgb) {
    root.style.setProperty('--shadow-glow-sm', `0 0 8px rgba(${primaryRgb}, 0.3)`);
    root.style.setProperty('--shadow-glow-md', `0 0 16px rgba(${primaryRgb}, 0.5)`);
    root.style.setProperty('--shadow-glow-lg', `0 0 24px rgba(${primaryRgb}, 0.7)`);
  }
}

/**
 * Convert hex color to RGB string for use in rgba()
 */
function hexToRgb(hex: string): string | null {
  const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
  return result
    ? `${parseInt(result[1], 16)}, ${parseInt(result[2], 16)}, ${parseInt(result[3], 16)}`
    : null;
}

/**
 * Load custom CSS file (for @font-face declarations, etc.)
 */
function loadCustomCss(url: string): void {
  // Check if already loaded
  if (document.querySelector(`link[href="${url}"]`)) return;
  
  const link = document.createElement('link');
  link.rel = 'stylesheet';
  link.href = url;
  document.head.appendChild(link);
}

// Export singleton config
export const branding = loadBrandingConfig();

// Default export for convenience
export default branding;
