#!/usr/bin/env python3
"""Genera los SVG de los fondos de RanitaxOS a partir de la rana de frogcam.

Uso: make_svgs.py <frog_mark.svg> <carpeta de salida>
Crea charca.svg, noche.svg, lirios.svg, minimal.svg (2560x1440) y pixel.svg (160x90).
Solo usa colores sólidos de la paleta (sin opacidades), para que el resultado no se salga de ella.
"""
import math
import random
import re
import sys

W, H = 2560, 1440
C = dict(fondo="#1a1b26", superficie="#24283b", borde="#2f344d", apagado="#565f89", texto="#c0caf5",
         texto2="#a9b1d6", rana="#9ece6a", claro="#b2e07f", medio="#8ec45a", brillo="#c3e894",
         oscuro="#5f8a39", blanco="#eef2ff", azul="#7aa2f7", ambar="#e0af68", rojo="#f7768e")


def rana_symbol(svg_mark):
    cuerpo = re.search(r"<svg[^>]*>(.*)</svg>", svg_mark, re.S).group(1)
    return f'<symbol id="rana" viewBox="0 0 256 256">{cuerpo}</symbol>'


# Silueta de la rana (cabeza y ojos) en un solo color.
SILUETA = ('<symbol id="silueta" viewBox="0 0 256 256">'
           '<path d="M128,74 C190,74 210,118 210,156 C210,198 172,220 128,220 C84,220 46,198 46,156 '
           'C46,118 66,74 128,74 Z"/><circle cx="86" cy="84" r="40"/><circle cx="170" cy="84" r="40"/></symbol>')


def rana(x, y, tam, ref="rana", extra=""):
    return f'<use href="#{ref}" x="{x:.0f}" y="{y:.0f}" width="{tam:.0f}" height="{tam:.0f}" {extra}/>'


def nenufar(cx, cy, r, color, vena=None, giro=0, aplaste=0.42):
    """Hoja de nenúfar con su muesca, vista en perspectiva."""
    a1, a2 = math.radians(giro - 14), math.radians(giro + 14)
    p1 = (cx + r * math.cos(a1), cy + r * math.sin(a1))
    p2 = (cx + r * math.cos(a2), cy + r * math.sin(a2))
    s = (f'<g transform="translate(0,{cy * (1 - aplaste):.1f}) scale(1,{aplaste})">'
         f'<path d="M{cx:.1f},{cy:.1f} L{p1[0]:.1f},{p1[1]:.1f} A{r},{r} 0 1 0 {p2[0]:.1f},{p2[1]:.1f} Z" fill="{color}"/>')
    if vena:
        for k in range(7):
            ang = math.radians(giro + 40 + k * 40)
            s += (f'<line x1="{cx:.1f}" y1="{cy:.1f}" x2="{cx + 0.8 * r * math.cos(ang):.1f}" '
                  f'y2="{cy + 0.8 * r * math.sin(ang):.1f}" stroke="{vena}" stroke-width="{max(2, r / 60):.1f}" '
                  f'stroke-linecap="round"/>')
    return s + "</g>"


def flor(cx, cy, r):
    s = ""
    for k in range(8):
        ang = k * 45
        s += (f'<ellipse cx="{cx}" cy="{cy - r * 0.5:.1f}" rx="{r * 0.28:.1f}" ry="{r * 0.6:.1f}" fill="{C["rojo"]}" '
              f'transform="rotate({ang} {cx} {cy})"/>')
    return s + f'<circle cx="{cx}" cy="{cy}" r="{r * 0.3:.1f}" fill="{C["ambar"]}"/>'


def doc(defs, cuerpo, w=W, h=H):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'viewBox="0 0 {w} {h}" width="{w}" height="{h}"><defs>{defs}</defs>{cuerpo}</svg>')


def degradado(id_, arriba, abajo):
    return (f'<linearGradient id="{id_}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{arriba}"/>'
            f'<stop offset="1" stop-color="{abajo}"/></linearGradient>')


def charca(sym):
    defs = sym + degradado("cielo", C["superficie"], C["fondo"])
    b = f'<rect width="{W}" height="{H}" fill="url(#cielo)"/>'
    for i, rx in enumerate(range(560, 1500, 170)):
        b += (f'<ellipse cx="1280" cy="1080" rx="{rx}" ry="{rx * 0.27:.0f}" fill="none" stroke="{C["borde"]}" '
              f'stroke-width="{6 - i * 0.6:.1f}"/>')
    b += nenufar(1280, 1080, 430, C["oscuro"], vena=C["medio"], giro=90)
    b += rana(1280 - 330, 1080 - 560, 660)
    return doc(defs, b)


def noche(sym):
    rnd = random.Random(7)
    defs = sym + degradado("cielo", C["fondo"], C["superficie"])
    defs += ('<mask id="luna"><rect width="100%" height="100%" fill="black"/>'
             '<circle cx="2060" cy="330" r="120" fill="white"/><circle cx="2110" cy="300" r="105" fill="black"/></mask>')
    b = f'<rect width="{W}" height="{H}" fill="url(#cielo)"/>'
    for _ in range(170):
        x, y = rnd.uniform(0, W), rnd.uniform(0, 1100)
        b += f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rnd.choice([1.6, 2.2, 2.2, 3, 4]):.1f}" fill="{C["blanco"]}"/>'
    b += f'<rect width="{W}" height="{H}" fill="{C["texto"]}" mask="url(#luna)"/>'
    b += rana(1280 - 380, 1215 - 0.46 * 760, 760)
    b += f'<rect y="1215" width="{W}" height="{H - 1215}" fill="{C["fondo"]}"/>'
    b += f'<rect y="1213" width="{W}" height="5" fill="{C["borde"]}"/>'
    for i, (w, y) in enumerate([(170, 1260), (120, 1300), (80, 1340), (46, 1380)]):
        b += f'<rect x="{2030 - w / 2:.0f}" y="{y}" width="{w}" height="5" rx="2.5" fill="{C["texto2"]}"/>'
    for x, y, w in [(500, 1290, 260), (760, 1350, 180), (1600, 1300, 220), (1250, 1400, 300)]:
        b += f'<rect x="{x}" y="{y}" width="{w}" height="4" rx="2" fill="{C["borde"]}"/>'
    return doc(defs, b)


def lirios(sym):
    rnd = random.Random(11)
    defs = sym + degradado("agua", C["fondo"], C["superficie"])
    b = f'<rect width="{W}" height="{H}" fill="url(#agua)"/>'
    hojas = []
    intentos = 0
    while len(hojas) < 22 and intentos < 2000:
        intentos += 1
        r = rnd.uniform(70, 230)
        x, y = rnd.uniform(80, W - 80), rnd.uniform(120, H - 60)
        if math.hypot(x - 1760, y - 930) < 380 + r:  # sitio de la hoja grande con la rana
            continue
        if any(math.hypot(x - hx, (y - hy) / 0.42) < (r + hr) * 1.05 for hx, hy, hr in hojas):
            continue
        hojas.append((x, y, r))
    for x, y, r in sorted(hojas, key=lambda t: t[1]):
        color = C["oscuro"] if rnd.random() < 0.7 else C["medio"]
        b += nenufar(x, y, r, color, vena=C["medio"] if color == C["oscuro"] else C["claro"], giro=rnd.uniform(0, 360))
    for x, y, r in rnd.sample(hojas, 5):
        b += flor(x + r * 0.15, y - r * 0.12, r * 0.42)
    b += nenufar(1760, 930, 330, C["oscuro"], vena=C["medio"], giro=80)
    b += rana(1760 - 150, 930 - 250, 300)
    return doc(defs, b)


def minimal(sym):
    defs = sym + SILUETA
    tam, x, y = 220, W - 220 - 140, H - 220 - 110
    b = f'<rect width="{W}" height="{H}" fill="{C["fondo"]}"/>'
    b += f'<g fill="{C["borde"]}">{rana(x, y, tam, "silueta")}</g>'
    esc = tam / 256
    for ex in (86, 170):
        b += f'<circle cx="{x + ex * esc:.1f}" cy="{y + 84 * esc:.1f}" r="{11 * esc * 1.6:.1f}" fill="{C["rana"]}"/>'
    return doc(defs, b)


def pixel(sym):
    w, h = 160, 90
    rnd = random.Random(3)
    b = f'<rect width="{w}" height="62" fill="{C["superficie"]}"/><rect y="62" width="{w}" height="{h - 62}" fill="{C["fondo"]}"/>'
    for _ in range(14):
        b += f'<rect x="{rnd.randrange(0, w)}" y="{rnd.randrange(0, 50)}" width="1" height="1" fill="{C["blanco"]}"/>'
    b += f'<ellipse cx="80" cy="70" rx="34" ry="9" fill="{C["oscuro"]}"/>'
    b += f'<ellipse cx="80" cy="69" rx="26" ry="6" fill="{C["medio"]}"/>'
    b += rana(80 - 24, 70 - 41, 48)
    return doc(sym, b, w, h)


def main():
    mark, salida = sys.argv[1], sys.argv[2]
    sym = rana_symbol(open(mark, encoding="utf-8").read())
    for nombre, f in [("charca", charca), ("noche", noche), ("lirios", lirios), ("minimal", minimal), ("pixel", pixel)]:
        with open(f"{salida}/{nombre}.svg", "w", encoding="utf-8") as fh:
            fh.write(f(sym))


if __name__ == "__main__":
    main()
