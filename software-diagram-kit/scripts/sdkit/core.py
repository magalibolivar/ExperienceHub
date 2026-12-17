"""Utilidades de dibujo comunes: medición de texto, primitivas SVG, página HTML y exportación."""
import asyncio
import html
import math
import os
import shutil
import subprocess

from .theme import C, T

E = lambda s: html.escape(str(s), quote=True)

# ───────────────────────── medición de texto
_font_path = None
_fc = {}


def _find_font():
    global _font_path
    if _font_path is not None:
        return _font_path
    cand = [T.get("font_file"), os.environ.get("SDKIT_FONT")]
    if shutil.which("fc-match"):
        try:
            out = subprocess.run(["fc-match", "-f", "%{file}", T.get("font_family", "Inter")],
                                 capture_output=True, text=True, timeout=10).stdout.strip()
            cand.append(out)
        except Exception:
            pass
    for c in cand:
        if c and os.path.exists(c):
            _font_path = c
            return c
    _font_path = ""
    return ""


def tw(text_, size=13.5, weight=400):
    """Ancho aproximado de un texto en px. Usa la fuente real si está disponible."""
    path = _find_font()
    if not path:
        return len(str(text_)) * size * (0.56 if weight < 600 else 0.6)
    try:
        from PIL import ImageFont
    except ImportError:
        return len(str(text_)) * size * 0.56
    k = (size, weight)
    if k not in _fc:
        f = ImageFont.truetype(path, int(round(size * 4)))
        try:
            f.set_variation_by_axes([weight])
        except Exception:
            pass
        _fc[k] = f
    return _fc[k].getlength(str(text_)) / 4.0


def wrap(s, maxw, size=13.5, weight=400):
    out = []
    for para in str(s).split("\n"):
        words = para.split(" ")
        cur = ""
        for w in words:
            t = (cur + " " + w).strip()
            if tw(t, size, weight) <= maxw or not cur:
                cur = t
            else:
                out.append(cur)
                cur = w
        out.append(cur)
    return out


# ───────────────────────── primitivas
def text(x, y, s, size=13.5, weight=400, color=None, anchor="start", italic=False, ls=None):
    st = ' font-style="italic"' if italic else ""
    lsp = f' letter-spacing="{ls}"' if ls else ""
    return (f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" font-weight="{weight}" fill="{color or C["ink"]}" '
            f'text-anchor="{anchor}"{st}{lsp}>{E(s)}</text>')


def mtext(x, y, lines, size=13.5, weight=400, color=None, anchor="start", lh=None, italic=False):
    lh = lh or size * 1.35
    return "".join(text(x, y + i * lh, l, size, weight, color, anchor, italic) for i, l in enumerate(lines))


def arrow_head(x, y, dx, dy, kind="open", color=None, size=9):
    """Punta de flecha en (x, y) apuntando en la dirección (dx, dy).
    kind: open (dependencia, mensaje de retorno), fill (mensaje, flujo), tri (herencia/realización),
    diamond (agregación), fdiamond (composición)."""
    color = color or C["line"]
    L = math.hypot(dx, dy) or 1
    ux, uy = dx / L, dy / L
    px, py = -uy, ux
    if kind == "tri":
        s, w = 13, 8
        a = (x - ux * s + px * w, y - uy * s + py * w)
        b = (x - ux * s - px * w, y - uy * s - py * w)
        return (f'<path d="M{x:.1f},{y:.1f} L{a[0]:.1f},{a[1]:.1f} L{b[0]:.1f},{b[1]:.1f} Z" fill="{C["bg"]}" '
                f'stroke="{color}" stroke-width="1.6" stroke-linejoin="round"/>')
    if kind == "fill":
        s, w = size, size * 0.55
        a = (x - ux * s + px * w, y - uy * s + py * w)
        b = (x - ux * s - px * w, y - uy * s - py * w)
        return f'<path d="M{x:.1f},{y:.1f} L{a[0]:.1f},{a[1]:.1f} L{b[0]:.1f},{b[1]:.1f} Z" fill="{color}"/>'
    if kind in ("diamond", "fdiamond"):
        s, w = 9, 6
        m = (x - ux * s, y - uy * s)
        e = (x - ux * 2 * s, y - uy * 2 * s)
        fill = color if kind == "fdiamond" else C["bg"]
        return (f'<path d="M{x:.1f},{y:.1f} L{m[0]+px*w:.1f},{m[1]+py*w:.1f} L{e[0]:.1f},{e[1]:.1f} '
                f'L{m[0]-px*w:.1f},{m[1]-py*w:.1f} Z" fill="{fill}" stroke="{color}" stroke-width="1.5"/>')
    s, w = size, size * 0.6
    a = (x - ux * s + px * w, y - uy * s + py * w)
    b = (x - ux * s - px * w, y - uy * s - py * w)
    return (f'<path d="M{a[0]:.1f},{a[1]:.1f} L{x:.1f},{y:.1f} L{b[0]:.1f},{b[1]:.1f}" fill="none" stroke="{color}" '
            f'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>')


def actor_svg(cx, top, label, color=None):
    color = color or C["ink"]
    h = top
    s = (f'<g stroke="{color}" stroke-width="1.8" fill="none" stroke-linecap="round">'
         f'<circle cx="{cx}" cy="{h+9}" r="8" fill="{C["bg"]}"/>'
         f'<line x1="{cx}" y1="{h+17}" x2="{cx}" y2="{h+38}"/>'
         f'<line x1="{cx-14}" y1="{h+24}" x2="{cx+14}" y2="{h+24}"/>'
         f'<line x1="{cx}" y1="{h+38}" x2="{cx-12}" y2="{h+54}"/>'
         f'<line x1="{cx}" y1="{h+38}" x2="{cx+12}" y2="{h+54}"/></g>')
    if label:
        s += mtext(cx, h + 72, label.split("\n"), 13, 600, C["ink"], "middle", 16)
    return s


def note_shape(x, y, w, h):
    f = 12
    return (f'<path d="M{x},{y} h{w-f} l{f},{f} v{h-f} h-{w} z" fill="{C["noteBg"]}"/>'
            f'<path d="M{x+w-f},{y} v{f} h{f} z" fill="{C["noteFold"]}"/>')


# ───────────────────────── página y exportación
def svg_doc(svg, W, H, title=None, subtitle=None):
    """SVG autónomo (con título y subtítulo dibujados dentro), útil para editar en otras herramientas."""
    pad = T["padding"]
    head = 0
    parts = []
    if title:
        parts.append(text(pad, pad + T["title_size"] * 0.8, title, T["title_size"], 700, C["ink"]))
        head += T["title_size"] + 6
    if subtitle:
        parts.append(text(pad, pad + head + T["subtitle_size"], subtitle, T["subtitle_size"], 400, C["sub"]))
        head += T["subtitle_size"] + 6
    if head:
        head += 24
    tot_w, tot_h = W + 2 * pad, H + head + 2 * pad
    ff = T.get("font_family", "Inter")
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{tot_w:.0f}" height="{tot_h:.0f}" '
            f'viewBox="0 0 {tot_w:.0f} {tot_h:.0f}" font-family="{E(ff)}, \'Helvetica Neue\', Arial, sans-serif">'
            f'<rect width="100%" height="100%" fill="{C["bg"]}"/>' + "".join(parts) +
            f'<g transform="translate({pad},{pad + head})">{svg}</g></svg>')


def html_page(svg_full):
    ff = T.get("font_family", "Inter")
    return (f'<!doctype html><html><head><meta charset="utf-8"><style>body{{margin:0;background:{C["bg"]}}}'
            f'#pg{{display:inline-block}}svg text{{font-family:{ff},"Helvetica Neue",Arial,sans-serif}}</style></head>'
            f'<body><div id="pg">{svg_full}</div></body></html>')


async def _png_all(jobs, scale):
    from playwright.async_api import async_playwright
    async with async_playwright() as p:
        exe = os.environ.get("SDKIT_CHROME") or next((c for c in ("/usr/bin/google-chrome", "/usr/bin/chromium")
                                                       if os.path.exists(c)), None)
        kw = {"args": ["--no-sandbox"]}
        if exe:
            kw["executable_path"] = exe
        b = await p.chromium.launch(**kw)
        pg = await b.new_page(viewport={"width": 1200, "height": 900}, device_scale_factor=scale)
        for html_path, png in jobs:
            await pg.goto("file://" + os.path.abspath(html_path))
            await pg.evaluate("document.fonts.ready")
            el = await pg.query_selector("#pg")
            await el.screenshot(path=png)
        await b.close()


def export(svg, W, H, out_base, title=None, subtitle=None, png=True):
    """Escribe <out_base>.svg, .html y (si Playwright está instalado) .png. Devuelve las rutas."""
    os.makedirs(os.path.dirname(os.path.abspath(out_base)), exist_ok=True)
    full = svg_doc(svg, W, H, title, subtitle)
    paths = []
    with open(out_base + ".svg", "w", encoding="utf-8") as f:
        f.write(full)
    paths.append(out_base + ".svg")
    with open(out_base + ".html", "w", encoding="utf-8") as f:
        f.write(html_page(full))
    paths.append(out_base + ".html")
    if png:
        try:
            asyncio.run(_png_all([(out_base + ".html", out_base + ".png")], T.get("scale", 2)))
            paths.append(out_base + ".png")
        except ImportError:
            print("  (Playwright no está instalado: se omite el PNG; el SVG y el HTML están listos)")
    return paths


def png_batch(html_paths, scale=None):
    """Genera los PNG de varias páginas HTML con un solo navegador. Devuelve False si falta Playwright."""
    try:
        asyncio.run(_png_all([(h, h[:-5] + ".png") for h in html_paths], scale or T.get("scale", 2)))
        return True
    except ImportError:
        print("  (Playwright no está instalado: se omiten los PNG; los SVG y HTML están listos)")
        return False
