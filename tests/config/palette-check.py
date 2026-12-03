#!/usr/bin/env python3
"""Comprueba que imágenes o archivos de texto usen la paleta de RanitaxOS.

Imágenes: k-means (k=8, sRGB) sobre los píxeles; cada color dominante debe quedar a una distancia
euclídea RGB <= 25 de algún color de la paleta. Dominante = grupo con al menos el 0,5 % de los píxeles:
con pocos colores, k=8 obliga a crear grupos diminutos de bordes suavizados (mezcla de dos colores de la paleta).
Texto (--css): cada #rrggbb, #rrggbbaa, rgb()/rgba() (decimal o hex de Hyprland) o *_color= de MangoHud debe ser exactamente un color de la paleta (sin contar el alfa).

Uso: palette-check.py <imagen>...   |   palette-check.py --css [--terminal] <archivo>...
  --terminal  admite además #bb9af7 y #7dcfff (solo para la configuración de la terminal).
Sale 0 si todo cumple, 1 si no.
"""
import re
import sys

PALETA = ["1a1b26", "24283b", "2f344d", "565f89", "a9b1d6", "c0caf5", "9ece6a", "b2e07f",
          "8ec45a", "c3e894", "5f8a39", "eef2ff", "7aa2f7", "e0af68", "f7768e"]
# Excepción de terminal (aprobada por el revisor, Task 7): morado y cian de Tokyo Night, solo con --terminal
# (Kitty y el prompt), para que los colores ANSI se distingan. Ninguna otra pieza puede usarlos.
TERMINAL = ["bb9af7", "7dcfff"]
PAL_RGB = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in PALETA]
UMBRAL = 25.0
K = 8
MIN_PARTE = 0.005


def kmeans(px, k, iters=30, seed=0):
    import numpy as np
    rng = np.random.default_rng(seed)
    # k-means++ para no empezar con centros repetidos.
    centros = [px[rng.integers(len(px))]]
    for _ in range(1, k):
        d = np.min(((px[:, None, :] - np.array(centros)[None]) ** 2).sum(-1), axis=1)
        if d.sum() == 0:
            centros.append(centros[-1])
            continue
        centros.append(px[rng.choice(len(px), p=d / d.sum())])
    c = np.array(centros, dtype=float)
    for _ in range(iters):
        etiqueta = ((px[:, None, :] - c[None]) ** 2).sum(-1).argmin(1)
        nuevo = np.array([px[etiqueta == i].mean(0) if (etiqueta == i).any() else c[i] for i in range(k)])
        if np.allclose(nuevo, c):
            break
        c = nuevo
    cuenta = np.bincount(etiqueta, minlength=k)
    return c, cuenta


def revisar_imagen(ruta):
    import numpy as np
    from PIL import Image
    img = Image.open(ruta).convert("RGB")
    px = np.asarray(img, dtype=float).reshape(-1, 3)
    rng = np.random.default_rng(1)
    if len(px) > 40000:
        px = px[rng.choice(len(px), 40000, replace=False)]
    centros, cuenta = kmeans(px, K)
    pal = np.array(PAL_RGB, dtype=float)
    ok = True
    for c, n in sorted(zip(centros, cuenta), key=lambda t: -t[1]):
        if n == 0:
            continue
        d = np.sqrt(((pal - c) ** 2).sum(1))
        i = int(d.argmin())
        if n / len(px) < MIN_PARTE:
            estado = "-"
        elif d[i] <= UMBRAL:
            estado = "ok"
        else:
            estado = "FUERA"
            ok = False
        hexa = "#%02x%02x%02x" % tuple(int(round(v)) for v in c)
        print(f"  {estado:5} {hexa} ({100 * n / len(px):5.1f} %) → #{PALETA[i]} a {d[i]:.1f}")
    return ok


# #rrggbb[aa]; rgb()/rgba() decimales; rgb(rrggbb)/rgba(rrggbbaa) de Hyprland; *_color=rrggbb de MangoHud.
COLOR = re.compile(r"#([0-9a-fA-F]{6})(?:[0-9a-fA-F]{2})?\b"
                   r"|rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)"
                   r"|rgba?\(([0-9a-fA-F]{6})(?:[0-9a-fA-F]{2})?\)"
                   r"|_color\s*=\s*([0-9a-fA-F]{6})\b")


def revisar_texto(ruta, permitidos=PALETA):
    malos = set()
    with open(ruta, encoding="utf-8") as f:
        for m in COLOR.finditer(f.read()):
            hexa = m.group(1) or m.group(5) or m.group(6)
            if hexa:
                h = hexa.lower()
            else:
                h = "%02x%02x%02x" % tuple(int(m.group(i)) for i in (2, 3, 4))
            if h not in permitidos:
                malos.add("#" + h)
    for h in sorted(malos):
        print(f"  FUERA {h}")
    return not malos


def main():
    args = sys.argv[1:]
    css = "--css" in args
    terminal = "--terminal" in args
    args = [a for a in args if a not in ("--css", "--terminal")]
    if not args:
        print(__doc__, file=sys.stderr)
        return 2
    todo_ok = True
    for ruta in args:
        print(ruta)
        ok = revisar_texto(ruta, PALETA + TERMINAL if terminal else PALETA) if css else revisar_imagen(ruta)
        todo_ok &= ok
    return 0 if todo_ok else 1


if __name__ == "__main__":
    sys.exit(main())
