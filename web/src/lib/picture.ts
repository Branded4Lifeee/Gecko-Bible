// A verse as a picture to share (lib/study/verse_picture.dart), drawn here on a
// canvas in the colours of the look in use. Nothing is sent anywhere.
import { themes, type ThemeName } from './themes';

const W = 1080;
const H = 1350;

function wrap(ctx: CanvasRenderingContext2D, text: string, width: number): string[] {
  const lines: string[] = [];
  let line = '';
  for (const word of text.split(/\s+/)) {
    const next = line ? `${line} ${word}` : word;
    if (ctx.measureText(next).width > width && line) {
      lines.push(line);
      line = word;
    } else line = next;
  }
  if (line) lines.push(line);
  return lines;
}

/** The verse and its reference as a PNG. */
export async function versePicture(verse: string, reference: string, theme: ThemeName): Promise<Blob> {
  const t = themes[theme];
  const canvas = document.createElement('canvas');
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d')!;
  await document.fonts?.load("48px Spectral").catch(() => []);
  ctx.fillStyle = t.base;
  ctx.fillRect(0, 0, W, H);
  const glow = ctx.createRadialGradient(W * 0.3, 0, 0, W * 0.3, 0, H * 0.8);
  glow.addColorStop(0, `${t.glow}55`);
  glow.addColorStop(1, `${t.glow}00`);
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, W, H);

  const clean = verse.replace(/\s+/g, ' ').trim();
  let size = clean.length > 300 ? 44 : clean.length > 180 ? 54 : clean.length > 90 ? 64 : 76;
  let lines: string[] = [];
  const room = H - 520;
  for (; size >= 30; size -= 2) {
    ctx.font = `${size}px Spectral, Georgia, serif`;
    lines = wrap(ctx, clean, W - 200);
    if (lines.length * size * 1.4 <= room) break;
  }
  const block = lines.length * size * 1.4;
  let y = (H - block) / 2 - 40;
  ctx.fillStyle = t.text;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'top';
  for (const l of lines) {
    ctx.fillText(l, W / 2, y);
    y += size * 1.4;
  }
  ctx.fillStyle = t.accent;
  ctx.font = '600 38px Spectral, Georgia, serif';
  ctx.fillText(reference.toUpperCase(), W / 2, y + 40);
  ctx.fillRect(W / 2 - 40, y + 20, 80, 3);
  ctx.fillStyle = t.muted;
  ctx.font = '28px Spectral, Georgia, serif';
  ctx.fillText('Branded 4 Life Study Bible', W / 2, H - 90);
  return new Promise((ok, no) => canvas.toBlob((b) => (b ? ok(b) : no(new Error('No picture'))), 'image/png'));
}

/** Shares the picture where the device can, or saves it. */
export async function sharePicture(blob: Blob, name: string) {
  const file = new File([blob], `${name}.png`, { type: 'image/png' });
  if (navigator.canShare?.({ files: [file] })) {
    try {
      await navigator.share({ files: [file], title: name });
      return;
    } catch {
      return;
    }
  }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `${name}.png`;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 10_000);
}
