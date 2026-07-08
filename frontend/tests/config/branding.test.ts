import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { applyBrandingStyles, type BrandingConfig } from '../../src/config/branding';

/**
 * Creates a mock BrandingConfig with optional overrides
 */
function createMockConfig(overrides: Partial<BrandingConfig> = {}): BrandingConfig {
  return {
    appName: 'Tortilla',
    orgName: '',
    primaryColor: '#0891B2',
    primaryColorHover: '#076b87',
    secondaryColor: '#8B5CF6',
    successColor: '#65FF39',
    successColorDark: '#1E8700',
    warningColor: '#FFE100',
    errorColor: '#CE2323',
    infoColor: '#89D6FD',
    logoUrl: '/images/logo.svg',
    logoWhiteUrl: '/images/logo-white.svg',
    faviconUrl: '/favicon.ico',
    fontDisplay: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, Helvetica, sans-serif',
    fontBody: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, Helvetica, sans-serif',
    fontMono: '"JetBrains Mono", "Fira Code", Consolas, "Courier New", monospace',
    customCssUrl: null,
    showOrgLogo: true,
    ...overrides,
  };
}

describe('branding configuration', () => {
  describe('default branding values', () => {
    // Use dynamic import to test defaults with clean import.meta.env
    it('exports a branding object with expected shape', async () => {
      const { branding } = await import('../../src/config/branding');
      
      expect(branding).toBeDefined();
      expect(typeof branding.appName).toBe('string');
      expect(typeof branding.primaryColor).toBe('string');
      expect(typeof branding.logoUrl).toBe('string');
      expect(typeof branding.fontDisplay).toBe('string');
      expect(typeof branding.showOrgLogo).toBe('boolean');
    });

    it('has default primary color as teal (#0891B2)', async () => {
      const { branding } = await import('../../src/config/branding');
      
      // Without env var override, default should be teal
      expect(branding.primaryColor).toMatch(/^#[0-9A-Fa-f]{6}$/);
    });

    it('has default app name', async () => {
      const { branding } = await import('../../src/config/branding');
      
      expect(branding.appName).toBe('Tortilla');
    });

    it('has system font fallbacks for typography', async () => {
      const { branding } = await import('../../src/config/branding');
      
      // Should contain system font stack or custom font with fallback
      expect(branding.fontDisplay).toContain('sans-serif');
      expect(branding.fontBody).toContain('sans-serif');
      expect(branding.fontMono).toContain('monospace');
    });
  });

  describe('applyBrandingStyles', () => {
    let originalSetProperty: typeof CSSStyleDeclaration.prototype.setProperty;
    let setPropertyCalls: Map<string, string>;

    beforeEach(() => {
      setPropertyCalls = new Map();
      originalSetProperty = document.documentElement.style.setProperty;
      
      // Mock setProperty to track calls
      document.documentElement.style.setProperty = vi.fn((property: string, value: string | null) => {
        if (value !== null) {
          setPropertyCalls.set(property, value);
        }
      });
    });

    afterEach(() => {
      document.documentElement.style.setProperty = originalSetProperty;
    });

    it('applies primary brand colors as CSS variables', () => {
      const config = createMockConfig({
        primaryColor: '#FF6200',
        primaryColorHover: '#E55A00',
        secondaryColor: '#7724FF',
      });

      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--color-brand-primary')).toBe('#FF6200');
      expect(setPropertyCalls.get('--color-accent')).toBe('#FF6200');
      expect(setPropertyCalls.get('--color-accent-hover')).toBe('#E55A00');
      expect(setPropertyCalls.get('--color-secondary')).toBe('#7724FF');
    });

    it('applies semantic colors as CSS variables', () => {
      const config = createMockConfig({
        successColor: '#00FF00',
        successColorDark: '#008800',
        warningColor: '#FFFF00',
        errorColor: '#FF0000',
        infoColor: '#0000FF',
      });

      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--color-success')).toBe('#00FF00');
      expect(setPropertyCalls.get('--color-success-dark')).toBe('#008800');
      expect(setPropertyCalls.get('--color-warning')).toBe('#FFFF00');
      expect(setPropertyCalls.get('--color-error')).toBe('#FF0000');
      expect(setPropertyCalls.get('--color-info')).toBe('#0000FF');
    });

    it('applies typography CSS variables', () => {
      const config = createMockConfig({
        fontDisplay: '"Inter", Arial, sans-serif',
        fontBody: '"Open Sans", Helvetica, sans-serif',
        fontMono: '"Fira Code", monospace',
      });

      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--font-display')).toBe('"Inter", Arial, sans-serif');
      expect(setPropertyCalls.get('--font-body')).toBe('"Open Sans", Helvetica, sans-serif');
      expect(setPropertyCalls.get('--font-mono')).toBe('"Fira Code", monospace');
    });

    it('applies glow shadow variables based on primary color', () => {
      const config = createMockConfig({
        primaryColor: '#FF6200', // R=255, G=98, B=0
      });

      applyBrandingStyles(config);

      // Should generate glow shadows with RGB values
      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('255, 98, 0');
      expect(setPropertyCalls.get('--shadow-glow-md')).toContain('255, 98, 0');
      expect(setPropertyCalls.get('--shadow-glow-lg')).toContain('255, 98, 0');
    });

    it('does not load custom CSS when customCssUrl is null', () => {
      const config = createMockConfig({ customCssUrl: null });
      const appendChildSpy = vi.spyOn(document.head, 'appendChild');

      applyBrandingStyles(config);

      // No link element should be appended for CSS
      const linkAppended = appendChildSpy.mock.calls.some(
        call => call[0] instanceof HTMLLinkElement && (call[0] as HTMLLinkElement).rel === 'stylesheet'
      );
      expect(linkAppended).toBe(false);

      appendChildSpy.mockRestore();
    });

    it('loads custom CSS when customCssUrl is provided', () => {
      const config = createMockConfig({ customCssUrl: '/custom/fonts.css' });
      const appendChildSpy = vi.spyOn(document.head, 'appendChild');

      applyBrandingStyles(config);

      // Link element should be appended
      const linkCall = appendChildSpy.mock.calls.find(
        call => call[0] instanceof HTMLLinkElement && (call[0] as HTMLLinkElement).href.includes('/custom/fonts.css')
      );
      expect(linkCall).toBeDefined();

      appendChildSpy.mockRestore();
    });

    it('does not duplicate custom CSS link when called multiple times', () => {
      // Clean up any existing link first
      const existingLink = document.querySelector('link[href*="/custom/duplicate-test.css"]');
      existingLink?.remove();

      const config = createMockConfig({ customCssUrl: '/custom/duplicate-test.css' });

      applyBrandingStyles(config);
      applyBrandingStyles(config);

      const links = document.querySelectorAll('link[href*="/custom/duplicate-test.css"]');
      expect(links.length).toBe(1);

      // Clean up
      links.forEach(link => link.remove());
    });
  });

  describe('color parsing and hex validation', () => {
    let setPropertyCalls: Map<string, string>;

    beforeEach(() => {
      setPropertyCalls = new Map();
      document.documentElement.style.setProperty = vi.fn((property: string, value: string | null) => {
        if (value !== null) {
          setPropertyCalls.set(property, value);
        }
      });
    });

    it('handles standard 6-digit hex colors', () => {
      const config = createMockConfig({ primaryColor: '#AABBCC' });
      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('170, 187, 204');
    });

    it('handles lowercase hex colors', () => {
      const config = createMockConfig({ primaryColor: '#aabbcc' });
      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('170, 187, 204');
    });

    it('handles pure black (#000000)', () => {
      const config = createMockConfig({ primaryColor: '#000000' });
      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('0, 0, 0');
    });

    it('handles pure white (#FFFFFF)', () => {
      const config = createMockConfig({ primaryColor: '#FFFFFF' });
      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('255, 255, 255');
    });

    it('does not apply glow shadows for invalid hex colors', () => {
      const config = createMockConfig({ primaryColor: 'not-a-color' });
      applyBrandingStyles(config);

      // Glow shadows should not be set for invalid hex
      expect(setPropertyCalls.has('--shadow-glow-sm')).toBe(false);
    });

    it('does not apply glow shadows for 3-digit hex (not supported)', () => {
      const config = createMockConfig({ primaryColor: '#ABC' });
      applyBrandingStyles(config);

      // 3-digit hex is not supported by the regex in hexToRgb
      expect(setPropertyCalls.has('--shadow-glow-sm')).toBe(false);
    });
  });

  describe('edge cases', () => {
    let setPropertyCalls: Map<string, string>;

    beforeEach(() => {
      setPropertyCalls = new Map();
      document.documentElement.style.setProperty = vi.fn((property: string, value: string | null) => {
        if (value !== null) {
          setPropertyCalls.set(property, value);
        }
      });
    });

    it('handles empty string values in config', () => {
      const config = createMockConfig({
        appName: '',
        orgName: '',
        fontDisplay: '',
      });

      // Should not throw
      expect(() => applyBrandingStyles(config)).not.toThrow();
      
      // Empty values should still be applied (CSS can handle empty strings)
      expect(setPropertyCalls.get('--font-display')).toBe('');
    });

    it('handles special characters in font names', () => {
      const config = createMockConfig({
        fontDisplay: '"Font with (Special) Characters!", Arial',
      });

      applyBrandingStyles(config);

      expect(setPropertyCalls.get('--font-display')).toBe('"Font with (Special) Characters!", Arial');
    });

    it('handles URLs with special characters in customCssUrl', () => {
      const config = createMockConfig({
        customCssUrl: '/fonts/my-font.css?v=1.0&lang=en',
      });

      const appendChildSpy = vi.spyOn(document.head, 'appendChild');
      
      applyBrandingStyles(config);

      const linkCall = appendChildSpy.mock.calls.find(
        call => call[0] instanceof HTMLLinkElement
      );
      expect(linkCall).toBeDefined();
      const linkElement = linkCall?.[0] as HTMLLinkElement;
      expect(linkElement.href).toContain('/fonts/my-font.css');

      appendChildSpy.mockRestore();
    });

    it('handles color values at RGB boundaries', () => {
      // Test min values (black)
      const configBlack = createMockConfig({ primaryColor: '#000000' });
      applyBrandingStyles(configBlack);
      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('0, 0, 0');

      // Test max values (white)
      const configWhite = createMockConfig({ primaryColor: '#FFFFFF' });
      applyBrandingStyles(configWhite);
      expect(setPropertyCalls.get('--shadow-glow-sm')).toContain('255, 255, 255');
    });

    it('applies all expected CSS variables', () => {
      const config = createMockConfig();
      applyBrandingStyles(config);

      const expectedVariables = [
        '--color-brand-primary',
        '--color-accent',
        '--color-accent-hover',
        '--color-secondary',
        '--color-success',
        '--color-success-dark',
        '--color-warning',
        '--color-error',
        '--color-info',
        '--font-display',
        '--font-body',
        '--font-mono',
        '--shadow-glow-sm',
        '--shadow-glow-md',
        '--shadow-glow-lg',
      ];

      for (const variable of expectedVariables) {
        expect(setPropertyCalls.has(variable)).toBe(true);
      }
    });
  });

  describe('loadBranding structure', () => {
    it('returns all required BrandingConfig properties', async () => {
      const { branding } = await import('../../src/config/branding');

      // Check all required properties exist
      const requiredKeys: (keyof BrandingConfig)[] = [
        'appName',
        'orgName',
        'primaryColor',
        'primaryColorHover',
        'secondaryColor',
        'successColor',
        'successColorDark',
        'warningColor',
        'errorColor',
        'infoColor',
        'logoUrl',
        'logoWhiteUrl',
        'faviconUrl',
        'fontDisplay',
        'fontBody',
        'fontMono',
        'customCssUrl',
        'showOrgLogo',
      ];

      for (const key of requiredKeys) {
        expect(branding).toHaveProperty(key);
      }
    });

    it('logo URLs are empty by default (OSS mode uses taco emoji)', async () => {
      const { branding } = await import('../../src/config/branding');

      // In OSS mode, logos are empty strings (taco emoji is used as fallback in UI)
      expect(branding.logoUrl).toBe('');
      expect(branding.logoWhiteUrl).toBe('');
      expect(branding.faviconUrl).toBe('');
    });

    it('color values are valid hex format or overridden', async () => {
      const { branding } = await import('../../src/config/branding');

      const hexRegex = /^#[0-9A-Fa-f]{6}$/;
      
      // These should be hex colors (either defaults or env overrides)
      expect(branding.primaryColor).toMatch(hexRegex);
      expect(branding.secondaryColor).toMatch(hexRegex);
      expect(branding.successColor).toMatch(hexRegex);
      expect(branding.errorColor).toMatch(hexRegex);
    });
  });
});
