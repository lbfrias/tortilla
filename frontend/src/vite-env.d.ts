/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_APP_NAME?: string;
  readonly VITE_ORG_NAME?: string;
  readonly VITE_PRIMARY_COLOR?: string;
  readonly VITE_SECONDARY_COLOR?: string;
  readonly VITE_SUCCESS_COLOR?: string;
  readonly VITE_ERROR_COLOR?: string;
  readonly VITE_LOGO_URL?: string;
  readonly VITE_LOGO_WHITE_URL?: string;
  readonly VITE_LOGO_DARK_URL?: string;
  readonly VITE_FONT_FAMILY?: string;
  readonly VITE_FONT_MONO?: string;
  readonly VITE_FONT_URL?: string;
  readonly VITE_FAVICON_URL?: string;
  readonly VITE_LABS_URL?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
