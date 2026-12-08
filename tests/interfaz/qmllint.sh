#!/usr/bin/env bash
# qmllint sobre TODOS los .qml de la interfaz (pkgs/ranitax-interfaz/files/ranitax).
#
# La interfaz importa:
#   - QtQuick* : los provee Qt (qt6-declarative).
#   - qs.*     : la raíz de la config de Quickshell, importable como módulo «qs».
#   - Quickshell*: los provee el paquete quickshell.
#
# En el equipo/builder con quickshell instalado, qmllint resuelve TODO y este script
# puede exigir que no haya ni un aviso (QMLLINT_STRICT=1). Donde quickshell NO está
# (p. ej. WSL sin el paquete, CI mínima), los tipos de Quickshell/qs no se resuelven y
# qmllint llena la salida de avisos de import; eso no es un fallo del código, así que por
# defecto solo son FATALES los errores que NO dependen de resolver tipos externos:
# errores de sintaxis (lexer/parser). Un binding roto de verdad (coma de más, llave sin
# cerrar, token inesperado) se caza siempre.
#
# Uso:
#   tests/interfaz/qmllint.sh            # falla ante errores de sintaxis; lista todo lo demás
#   QMLLINT_STRICT=1 tests/interfaz/qmllint.sh   # además cualquier aviso es fatal (builder)
#   QMLLINT=/ruta/a/qmllint tests/interfaz/qmllint.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# RANITAX_QML_ROOT permite apuntar a otra raíz (lo usan los tests para el control negativo).
QMLROOT="${RANITAX_QML_ROOT:-$ROOT/pkgs/ranitax-interfaz/files/ranitax}"

QMLLINT="${QMLLINT:-}"
if [ -z "$QMLLINT" ]; then
    for c in qmllint /usr/lib/qt6/bin/qmllint /usr/lib/qt6/qmllint; do
        command -v "$c" >/dev/null 2>&1 && { QMLLINT="$c"; break; }
        [ -x "$c" ] && { QMLLINT="$c"; break; }
    done
fi
[ -n "$QMLLINT" ] && command -v "$QMLLINT" >/dev/null 2>&1 || [ -x "$QMLLINT" ] || {
    echo "qmllint no encontrado (instala qt6-declarative o define QMLLINT=…)" >&2
    exit 2
}

# «qs» = la raíz de la config; se mapea con un directorio temporal de enlaces para que
# «import qs.services» apunte a …/ranitax/services, como en tiempo de ejecución.
QSMAP="$(mktemp -d)"
trap 'rm -rf "$QSMAP"' EXIT
ln -s "$QMLROOT" "$QSMAP/qs"

IMPORTS=(-I "$QMLROOT" -I "$QSMAP")
for d in /usr/lib/qt6/qml /usr/lib/x86_64-linux-gnu/qt6/qml "$("$QMLLINT" --help >/dev/null 2>&1; echo)"; do
    [ -n "$d" ] && [ -d "$d" ] && IMPORTS+=(-I "$d")
done

# quickshell instalado -> modo estricto automático (salvo que se pida lo contrario).
STRICT="${QMLLINT_STRICT:-}"
if [ -z "$STRICT" ]; then
    if [ -d /usr/lib/qt6/qml/Quickshell ] || [ -d /usr/lib/x86_64-linux-gnu/qt6/qml/Quickshell ]; then
        STRICT=1
    else
        STRICT=0
    fi
fi

# Errores de sintaxis: no dependen de resolver tipos externos.
SYNTAX='Expected token|Unexpected token|Syntax error|Unterminated|Expected a qualified name|Expected expression'

fail=0
degraded=0
checked=0
while IFS= read -r f; do
    checked=$((checked + 1))
    out="$("$QMLLINT" "${IMPORTS[@]}" "$f" 2>&1)"
    status=$?
    rel="${f#"$ROOT"/}"

    if echo "$out" | grep -qE "$SYNTAX"; then
        echo "✗ SINTAXIS  $rel"
        echo "$out" | grep -E "$SYNTAX" | sed 's/^/    /'
        fail=$((fail + 1))
        continue
    fi

    if [ "$STRICT" = 1 ]; then
        # Con los tipos resueltos, cualquier Warning/Error cuenta (salvo el builtin ambiental jsroot).
        real="$(echo "$out" | grep -E '^(Warning|Error):' | grep -vE 'jsroot\.qmltypes|importing base modules' || true)"
        if [ -n "$real" ]; then
            echo "✗ $rel"
            echo "$real" | sed 's/^/    /'
            fail=$((fail + 1))
        fi
    else
        # Sin quickshell no se resuelven los tipos de Quickshell/qs, así que los avisos son casi todos
        # ruido de imports. En este modo solo la sintaxis (comprobada arriba) es fiable; se cuenta como
        # «degradado» para dejar constancia de que el chequeo de tipos espera al builder.
        degraded=$((degraded + 1))
    fi
done < <(find "$QMLROOT" -name '*.qml' | sort)

echo "----"
echo "qmllint: $checked archivos  ·  modo $([ "$STRICT" = 1 ] && echo estricto || echo 'degradado (sin quickshell)')"
if [ "$fail" -gt 0 ]; then
    echo "FALLA: $fail archivo(s) con errores."
    exit 1
fi
[ "$degraded" -gt 0 ] && echo "($degraded archivo(s) con avisos no fatales fuera del builder)"
echo "OK: sin errores."
exit 0
