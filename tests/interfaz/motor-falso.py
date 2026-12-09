#!/usr/bin/env python3
"""Motor falso con la API de Ollama, para probar ranitax-ia sin modelos ni internet.

Uso: motor-falso.py <puerto> <registro>
Escucha SOLO en 127.0.0.1 y anota en <registro> cada pedido (método, ruta y cuerpo JSON).
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

PUERTO = int(sys.argv[1])
REGISTRO = sys.argv[2]


class Motor(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def anotar(self, cuerpo):
        with open(REGISTRO, "a", encoding="utf-8") as f:
            f.write(json.dumps({"metodo": self.command, "ruta": self.path, "cuerpo": cuerpo}) + "\n")

    def leer(self):
        n = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(n) or b"null")

    def responder(self, lineas, codigo=200):
        self.send_response(codigo)
        self.send_header("Content-Type", "application/x-ndjson")
        self.end_headers()
        for l in lineas:
            self.wfile.write((json.dumps(l) + "\n").encode())
            self.wfile.flush()

    def do_GET(self):
        self.anotar(None)
        if self.path == "/api/version":
            self.responder([{"version": "0.0.0-prueba"}])
        elif self.path == "/api/tags":
            self.responder([{"models": [{"name": "qwen2.5:0.5b", "size": 397821319}]}])
        else:
            self.responder([{"error": "no existe"}], 404)

    def do_POST(self):
        cuerpo = self.leer()
        self.anotar(cuerpo)
        if self.path == "/api/chat":
            self.responder([
                {"message": {"role": "assistant", "content": "Hola, "}, "done": False},
                {"message": {"role": "assistant", "content": "usa\tribbit update.\nListo."}, "done": False},
                {"message": {"role": "assistant", "content": ""}, "done": True},
            ])
        elif self.path == "/api/pull" and "enorme" in str((cuerpo or {}).get("name", "")):
            # una capa de 1 PB: no cabe en ningún disco
            self.responder([
                {"status": "pulling", "digest": "sha256:aa", "total": 10 ** 15, "completed": 0},
                {"status": "pulling", "digest": "sha256:aa", "total": 10 ** 15, "completed": 10 ** 6},
                {"status": "success"},
            ])
        elif self.path == "/api/pull":
            self.responder([
                {"status": "descargando", "total": 100, "completed": 50},
                {"status": "descargando", "total": 100, "completed": 100},
                {"status": "success"},
            ])
        else:
            self.responder([{"error": "no existe"}], 404)

    def do_DELETE(self):
        self.anotar(self.leer())
        self.responder([])


HTTPServer(("127.0.0.1", PUERTO), Motor).serve_forever()
