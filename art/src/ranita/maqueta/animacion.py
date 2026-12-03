"""Maqueta (desechable) de la animación de instalación: escribe un SVG por fotograma.

  python3 animacion.py <dir-salida> [fps]

Escena: anillo de progreso 0→100 % alrededor de la rana; las pupilas siguen la punta del anillo con algo de
retraso; parpadeos y respiración; al 100 % mira al frente, guiña con boca feliz y el anillo brilla.
Solo sirve para ver el movimiento y aprobarlo; la versión real se hará en QML (Calamares/Quickshell) y Plymouth.
"""
import math
import pathlib
import re
import sys

AQUI = pathlib.Path(__file__).parent
SALIDA = pathlib.Path(sys.argv[1]); SALIDA.mkdir(parents=True, exist_ok=True)
FPS = int(sys.argv[2]) if len(sys.argv) > 2 else 30

W, H = 1280, 720
CX, CY = W / 2, 330          # centro de la escena (rana + anillo)
ESCALA = 0.40                # rana 1024 u → ~410 px
R_ANILLO = 205

# --- tiempos (s) ---
T_INICIO = 0.6               # entra la escena
T_PROG = 7.5                 # duración del 0→100 %
T_FIN = T_INICIO + T_PROG
T_TOTAL = T_FIN + 3.2
PARPADEOS = [2.1, 4.6, 4.95, 6.9]   # el 4.6/4.95 es un doble parpadeo

rana_src = (AQUI.parent / "ranita.svg").read_text(encoding="utf-8")
interior = rana_src[rana_src.index(">", rana_src.index("<svg")) + 1: rana_src.rindex("</svg>")]


def suave(x):            # ease-in-out
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def rebote(x):           # OutBack
    x = max(0.0, min(1.0, x)); c = 1.7
    return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2


def progreso(t):
    """Progreso "realista": avanza a tirones como una instalación real."""
    x = max(0.0, min(1.0, (t - T_INICIO) / T_PROG))
    # pasos irregulares suavizados
    return suave(x) * 0.25 + x * 0.75 + 0.02 * math.sin(x * 19) * (1 - x) * x


CIERRA, CERRADO, ABRE = 0.08, 0.06, 0.12   # parpadeo de dibujo animado: cierra rápido, abre más lento


def parpado(t):
    """0 = abierto, 1 = cerrado."""
    k = 0.0
    for p in PARPADEOS:
        d = t - p
        if d < 0:
            continue
        if d < CIERRA:
            k = max(k, suave(d / CIERRA))
        elif d < CIERRA + CERRADO:
            k = 1.0
        elif d < CIERRA + CERRADO + ABRE:
            k = max(k, 1 - suave((d - CIERRA - CERRADO) / ABRE))
    return k


estado = {"mx": 0.0, "my": 0.0}


def fotograma(i):
    t = i / FPS
    s = interior
    p = progreso(t)
    fin = t >= T_FIN
    tf = t - T_FIN

    # --- mirada: hacia la punta del anillo (0 % arriba, sentido horario); al final, al frente ---
    th = 2 * math.pi * p
    if not fin:
        objetivo = (26 * math.sin(th), -26 * math.cos(th)) if t > T_INICIO else (0.0, 0.0)
    else:
        objetivo = (0.0, 0.0)
    seg = 0.25 if not fin else 0.12      # retraso de la mirada (persigue la punta)
    a = 1 - math.exp(-1 / (FPS * seg))
    estado["mx"] += (objetivo[0] - estado["mx"]) * a
    estado["my"] += (objetivo[1] - estado["my"]) * a
    mx, my = estado["mx"], estado["my"]
    # --- parpadeo: el ojo (blanco + pupila) se aplasta en vertical hasta quedar como una línea "‿" ---
    guino = fin and tf > 0.5
    k = parpado(t) if not guino else 0.0
    kw = suave((tf - 0.5) / 0.12) if guino else 0.0      # el guiño cierra el ojo izquierdo igual que un parpadeo
    lineas = ""
    for lado, cx, cy, kk in (("izq", 368, 330, max(k, kw)), ("der", 656, 330, k)):
        sy = 1 - 0.94 * kk
        aplasta = f"translate({cx} {cy}) scale(1 {sy:.3f}) translate({-cx} {-cy})"
        oculto = ' display="none"' if kk > 0.8 else ""   # cerrado: fuera el blanco y la pupila
        s = s.replace(f'<g id="ojo-{lado}-blanco">', f'<g id="ojo-{lado}-blanco"{oculto} transform="{aplasta}">')
        s = s.replace(f'<g id="pupila-{lado}">',
                      f'<g id="pupila-{lado}"{oculto} transform="{aplasta} translate({mx:.2f} {my * sy:.2f})">')
        if kk > 0.8 and not (lado == "izq" and kw > 0.8):
            lineas += (f'<path d="M {cx - 46} {cy - 4} Q {cx} {cy + 26} {cx + 46} {cy - 4}" fill="none" '
                       f'stroke="#4a7330" stroke-width="13" stroke-linecap="round"/>')
    s = s.replace('<g id="nariz">', lineas + '<g id="nariz">', 1)

    # --- guiño final: ojo izquierdo "^" feliz + boca abierta ---
    if kw > 0.8:
        s = s.replace('<g id="guino-izq" display="none">', '<g id="guino-izq">')
    if guino:
        s = s.replace('<g id="boca-sonrisa">', '<g id="boca-sonrisa" display="none">')
        s = s.replace('<g id="boca-feliz" display="none">', '<g id="boca-feliz">')

    # --- cuerpo: respiración + rebote al guiñar ---
    resp = 1 + 0.012 * math.sin(2 * math.pi * t / 3.0)
    salto = 1.0
    if guino:
        x = (tf - 0.5) / 0.45
        if x < 1:
            salto = 1 + 0.06 * math.sin(x * math.pi) * (1 - x * 0.3)
    entrada = rebote(t / T_INICIO) if t < T_INICIO else 1.0
    sy = ESCALA * resp * salto * entrada
    sx = ESCALA * (2 - resp) ** 0.5 * entrada * (1 + (salto - 1) * 0.4)
    base_y = 800                          # la rana "respira" desde los pies
    rana = (f'<g transform="translate({CX} {CY + (base_y - 540) * ESCALA}) scale({sx:.4f} {sy:.4f}) '
            f'translate(-512 {-base_y})">{s}</g>')

    # --- anillo ---
    opac = suave(t / T_INICIO)
    pista = (f'<circle cx="{CX}" cy="{CY}" r="{R_ANILLO}" fill="none" stroke="#2f344d" '
             f'stroke-width="10" opacity="{opac:.2f}"/>')
    circ = 2 * math.pi * R_ANILLO
    largo = circ * min(p, 1.0)
    brillo = 0.0
    if fin:
        brillo = math.sin(min(tf / 1.1, 1) * math.pi)          # pulso al completar
    ancho = 10 + 6 * brillo
    arco = (f'<circle cx="{CX}" cy="{CY}" r="{R_ANILLO}" fill="none" stroke="url(#verde)" '
            f'stroke-width="{ancho:.1f}" stroke-linecap="round" stroke-dasharray="{largo:.1f} {circ:.1f}" '
            f'transform="rotate(-90 {CX} {CY})" opacity="{opac:.2f}"/>')
    halo = (f'<circle cx="{CX}" cy="{CY}" r="{R_ANILLO}" fill="none" stroke="#b2e07f" stroke-width="{18 + 30 * brillo:.1f}" '
            f'opacity="{0.35 * brillo:.2f}" filter="url(#difuso)"/>') if fin else ""
    punta = ""
    if t > T_INICIO and not fin:
        px, py = CX + R_ANILLO * math.sin(th), CY - R_ANILLO * math.cos(th)
        punta = (f'<circle cx="{px:.1f}" cy="{py:.1f}" r="16" fill="#d6f0ae" opacity="0.55" filter="url(#difuso)"/>'
                 f'<circle cx="{px:.1f}" cy="{py:.1f}" r="7" fill="#f7f9ff"/>')

    # --- textos ---
    if not fin:
        pct = f"{int(min(p, 1) * 100)} %"
        sub = "Instalando RanitaxOS"
    else:
        pct = "¡Listo!"
        sub = "RanitaxOS está instalado"
    op_txt = suave(t / T_INICIO)
    textos = (f'<text x="{CX}" y="{CY + R_ANILLO + 78}" text-anchor="middle" font-family="Adwaita Sans, sans-serif" '
              f'font-size="34" font-weight="600" fill="#c0caf5" opacity="{op_txt:.2f}">{pct}</text>'
              f'<text x="{CX}" y="{CY + R_ANILLO + 116}" text-anchor="middle" font-family="Adwaita Sans, sans-serif" '
              f'font-size="20" fill="#565f89" opacity="{op_txt:.2f}">{sub}</text>')

    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
  <defs>
    <radialGradient id="fondo" cx="50%" cy="42%" r="70%">
      <stop offset="0" stop-color="#24283b"/><stop offset="1" stop-color="#16161e"/>
    </radialGradient>
    <linearGradient id="verde" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#d6f0ae"/><stop offset="1" stop-color="#8ec45a"/>
    </linearGradient>
    <filter id="difuso" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="8"/></filter>
  </defs>
  <rect width="{W}" height="{H}" fill="url(#fondo)"/>
  {pista}{halo}{arco}{punta}
  {rana}
  {textos}
</svg>'''
    (SALIDA / f"f{i:04d}.svg").write_text(svg, encoding="utf-8")


n = int(T_TOTAL * FPS)
for i in range(n):
    fotograma(i)
print(n)
