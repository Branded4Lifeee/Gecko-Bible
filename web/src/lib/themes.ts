// The design tokens. Each look is a set of values; the layout never names a
// colour directly, so a new look (or the chosen design concept) is a change here.
// Dark and Light follow the fire cross icon: warm black, gold and ember.
// Sepia and Woodsy come from lib/theme.dart in the Android app.
import { msg } from './i18n/msg';

export type ThemeName = 'dark' | 'light' | 'sepia' | 'woodsy';

export interface Theme {
  label: string;
  /** Page background, and the base of the moving backdrop. */
  base: string;
  /** The glow of the backdrop's bands of light. */
  glow: string;
  surface: string;
  raised: string;
  line: string;
  text: string;
  muted: string;
  accent: string;
  headingFont: string;
  dark: boolean;
}

export const themes: Record<ThemeName, Theme> = {
  dark: {
    label: msg('Dark'),
    base: '#0b0908',
    glow: '#d9742a',
    surface: '#131010',
    raised: '#1a1614',
    line: '#2f2824',
    text: '#f2ebdf',
    muted: '#a99e8f',
    accent: '#dcb36a',
    headingFont: 'Spectral',
    dark: true,
  },
  light: {
    label: msg('Light'),
    base: '#faf8f4',
    glow: '#d9a35a',
    surface: '#f3efe8',
    raised: '#ffffff',
    line: '#e3ddd2',
    text: '#1c1814',
    muted: '#635b50',
    accent: '#9a4a17',
    headingFont: 'Spectral',
    dark: false,
  },
  sepia: {
    label: msg('Sepia'),
    base: '#f4ecd8',
    glow: '#b98a3a',
    surface: '#ede3cb',
    raised: '#f8f1e0',
    line: '#d6c9a8',
    text: '#2b2216',
    muted: '#6b5b43',
    accent: '#8a5a1e',
    headingFont: 'Spectral',
    dark: false,
  },
  woodsy: {
    label: msg('Woodsy'),
    base: '#1b1510',
    glow: '#e48b45',
    surface: '#211a14',
    raised: '#2a2018',
    line: '#4a3a2a',
    text: '#f1e7d3',
    muted: '#bfae92',
    accent: '#e48b45',
    headingFont: 'Zilla Slab',
    dark: true,
  },
};

export const themeNames = Object.keys(themes) as ThemeName[];

export function isThemeName(v: unknown): v is ThemeName {
  return typeof v === 'string' && v in themes;
}

/** "#rrggbb" to [r, g, b] in 0..1, for the backdrop's shader. */
export function rgb(hex: string): [number, number, number] {
  const n = parseInt(hex.slice(1), 16);
  return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
}

/** WCAG contrast ratio between two "#rrggbb" colours. */
export function contrast(a: string, b: string): number {
  const lum = (hex: string) => {
    const c = rgb(hex).map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
  };
  const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p);
  return (x + 0.05) / (y + 0.05);
}
