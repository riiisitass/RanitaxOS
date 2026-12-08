#!/usr/bin/env python3
"""Busca manejadores de señal repetidos (dos «onAlgo:» en el mismo objeto QML).

QML rechaza el archivo entero en ese caso («Property value set multiple times»), así que
un servicio con el error no carga y todo lo que depende de él falla en silencio.
Recorre línea a línea llevando una pila de bloques «{ }»; los textos entre comillas y los
comentarios se ignoran para que una llave dentro de un texto no desordene la pila.
Uso: manejadores-duplicados.py <raíz de la interfaz>
"""
import os
import re
import sys

HANDLER = re.compile(r"\s*(on[A-Z]\w*)\s*:")
STRING = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')


def revisar(path):
    errores = []
    pila = [0]
    siguiente = 1
    vistos = {}
    for n, linea in enumerate(open(path, encoding="utf-8"), 1):
        codigo = STRING.sub('""', linea).split("//")[0]
        m = HANDLER.match(codigo)
        if m:
            clave = (pila[-1], m.group(1))
            if clave in vistos:
                errores.append(f"{path}:{n}: {m.group(1)} repetido (antes en la línea {vistos[clave]})")
            else:
                vistos[clave] = n
        for ch in codigo:
            if ch == "{":
                pila.append(siguiente)
                siguiente += 1
            elif ch == "}" and len(pila) > 1:
                pila.pop()
    return errores


def main():
    raiz = sys.argv[1]
    errores = []
    for d, _, archivos in os.walk(raiz):
        for f in sorted(archivos):
            if f.endswith(".qml"):
                errores += revisar(os.path.join(d, f))
    for e in errores:
        print(e)
    return 1 if errores else 0


if __name__ == "__main__":
    sys.exit(main())
