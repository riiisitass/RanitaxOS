"""Genera los logos monocromos de la ranita a partir de ranita.svg y ranita-logo.svg.

  python3 mono.py   ->  logo-circulo[-engranaje].svg  (rana blanca en círculo oscuro)
                        logo-silueta[-engranaje].svg  (silueta oscura con detalles blancos)
"""
import pathlib

AQUI = pathlib.Path(__file__).parent
OSCURO, GRIS, BLANCO = "#1a1b26", "#3b4261", "#f7f9ff"


def sin_sombra(s):
    i = s.index('<g id="sombra-suelo">')
    s = s[:i] + s[s.index("</g>", i) + 4:]
    # sin el brillo de la cabeza (en monocromo se ve como una franja)
    return s.replace('<ellipse cx="512" cy="392" rx="120" ry="34" fill="#fff" opacity="0.13"/>', "")


def circulo(s):
    """Rana blanca dentro de un círculo oscuro; líneas interiores oscuras."""
    s = sin_sombra(s)
    s = (s.replace(".c  { fill: #4a7330; }", f".c  {{ fill: {OSCURO}; }}")
          .replace(".p  { fill: #b2e07f; }", f".p  {{ fill: {BLANCO}; }}")
          .replace(".s  { fill: #8ec45a; }", ".s  { fill: #c9cfdf; }")
          .replace(".z  { fill: #d6f0ae; }", ".z  { fill: #e6e9f3; }")
          .replace("stroke: #4a7330", f"stroke: {OSCURO}")
          .replace('stroke="#4a7330"', f'stroke="{OSCURO}"')
          .replace('fill="#4a7330"', f'fill="{OSCURO}"')
          .replace('stroke="#b2e07f"', f'stroke="{BLANCO}"')
          .replace('fill="#b2e07f"', f'fill="{OSCURO}"')       # hoja del engranaje
          .replace('fill="#8ec45a"', f'fill="{OSCURO}"')       # dientes del engranaje
          .replace('fill="#d6f0ae"', f'fill="{BLANCO}"')       # centro del engranaje
          .replace('fill="#ffb7a3" opacity="0.8"', f'fill="{OSCURO}" opacity="0.18"'))
    # anillo en los ojos para que no se pierdan en la cabeza blanca
    s = s.replace('r="72" fill="#f7f9ff"/>', f'r="72" fill="{BLANCO}" stroke="{OSCURO}" stroke-width="9"/>')
    return s.replace('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">',
                     '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">\n'
                     f'  <circle cx="512" cy="512" r="500" fill="{OSCURO}"/>\n'
                     '  <g transform="translate(512 500) scale(1.02) translate(-512 -519)">', 1
                     ).replace("</svg>", "  </g>\n</svg>")


def silueta(s):
    """Silueta oscura; ojos, líneas y detalles en blanco."""
    s = sin_sombra(s)
    return (s.replace(".c  { fill: #4a7330; }", f".c  {{ fill: {OSCURO}; }}")
             .replace(".p  { fill: #b2e07f; }", f".p  {{ fill: {OSCURO}; }}")
             .replace(".s  { fill: #8ec45a; }", f".s  {{ fill: {GRIS}; }}")
             .replace(".z  { fill: #d6f0ae; }", ".z  { fill: #262a3b; }")
             .replace("stroke: #4a7330", f"stroke: {BLANCO}")
             .replace('stroke="#4a7330"', f'stroke="{BLANCO}"')
             .replace('fill="#4a7330"', f'fill="{BLANCO}"')
             .replace('stroke="#b2e07f"', f'stroke="{OSCURO}"')
             .replace('fill="#b2e07f"', f'fill="{BLANCO}"')
             .replace('fill="#8ec45a"', f'fill="{OSCURO}"')
             .replace('fill="#d6f0ae"', f'fill="{OSCURO}"')
             .replace('fill="#ffb7a3" opacity="0.8"', f'fill="{BLANCO}" opacity="0.85"'))


for base, sufijo in (("ranita.svg", ""), ("ranita-logo.svg", "-engranaje")):
    src = (AQUI / base).read_text(encoding="utf-8")
    (AQUI / f"logo-circulo{sufijo}.svg").write_text(circulo(src), encoding="utf-8")
    (AQUI / f"logo-silueta{sufijo}.svg").write_text(silueta(src), encoding="utf-8")
