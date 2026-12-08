# Asistente con IA local

Un chat que funciona sin internet, en el equipo de la persona. Viene **apagado**. Se activa en
Personalizar → Asistente y se abre con Super + Shift + A o desde el menú Ranitax.

## Piezas

| Pieza | Qué hace |
| :--- | :--- |
| `ribbit ia estado\|recomendar [--tsv]` | Lee la memoria (`/proc/meminfo`) y la gráfica (`/sys/bus/pci`) y recomienda el motor y el modelo. |
| `ribbit ia instalar [--progreso]` / `quitar` | Instala la variante de Ollama de `[extra]` que corresponde a la gráfica. Pide root y no habilita `ollama.service`. |
| `ranitax-ia` (`/usr/bin`) | Cliente de Ollama: `servidor`, `listo`, `modelos`, `descargar`, `borrar`, `chat` y `auditar`. |
| `services/Assistant.qml` | Estado y conversación. Levanta el motor solo mientras hace falta. |
| `modules/assistant/AssistantPanel.qml` | El panel. Se carga con `LazyPanel` y solo si el asistente está activado. |
| `modules/personalize/AssistantPage.qml` | Interruptor, datos del equipo, modelo recomendado y privacidad. |

## Motor y modelo según el equipo

| Gráfica | Paquete |
| :--- | :--- |
| NVIDIA | `ollama-cuda` |
| AMD / Intel | `ollama-vulkan` |
| Sin gráfica | `ollama` (procesador) |

| Memoria | Modelo (familia Qwen2.5, Apache-2.0) | Descarga |
| :--- | :--- | :--- |
| Menos de 4 GB | ninguno: iría muy lento | — |
| 4–5 GB | `qwen2.5:0.5b`: se equivoca seguido | ~0,4 GB |
| 6–15 GB | `qwen2.5:1.5b` | ~1 GB |
| 16 GB o más, o 6 GB de video | `qwen2.5:7b` | ~4,7 GB |

Ollama tiene licencia MIT y está en `[extra]`. Ni el motor ni los modelos van en la ISO. Los modelos
se guardan en `~/.ollama` de cada persona.

## Coste y Modo Juego

- **Apagado** (lo predeterminado): el panel no se carga y no corre ningún proceso.
- **Encendido**: `ollama serve` corre mientras el panel está abierto, mientras responde o descarga,
  y 2 minutos más después de cerrarlo. El modelo se descarga de la memoria a los 5 minutos sin uso
  (`OLLAMA_KEEP_ALIVE`).
- **Modo Juego**: corta la respuesta en curso y apaga el motor. El panel muestra «En pausa».

## Privacidad: qué usa la red y cómo comprobarlo

- `ranitax-ia` solo arma URLs hacia `127.0.0.1`. La dirección no se lee de `OLLAMA_HOST` y las
  peticiones no pasan por proxies. Los tests lo verifican sobre el código y en ejecución.
- El motor escucha en `127.0.0.1:11435` (aparte del 11434 de un `ollama.service` de sistema).
- `OLLAMA_NO_CLOUD=1` siempre. Sin esa variable, Ollama 0.40 abre al arrancar una conexión a
  internet (34.36.133.15:443) aunque no se use. Se comprobó con `ss` en WSL; con la variable, cero
  conexiones.
- `OLLAMA_ORIGINS` vacío: ninguna página web puede hablar con el motor.
- Usan internet solo dos acciones que la persona pide: instalar el motor (pacman) y descargar un
  modelo (registro de Ollama).
- Auditoría: `ranitax-ia auditar` lista las conexiones TCP del motor y sale con 1 si alguna sale del
  equipo. Justo después de una descarga aparecen las de esa descarga, que se cierran solas en unos
  2 minutos.

## Lo que sabe

El prompt de sistema le da los atajos reales (la lista de `ranitax-keys`, Super + F1), la ayuda de
`ribbit` y las tareas frecuentes: actualizar, volver atrás, diagnóstico, limpiar, la Tienda y el
Modo Juego. Además le prohíbe proponer comandos que apaguen, borren o formateen. Los modelos
chicos igual se equivocan: el panel avisa que hay que revisar los comandos antes de ejecutarlos.

## Pendiente de banco

- La calidad de las respuestas con `qwen2.5:7b`. En WSL solo se probaron el 0.5b y el 1.5b, que
  aciertan los atajos pero inventan pasos (por ejemplo, cómo volver atrás).
- `ollama-cuda` y `ollama-vulkan` con gráficas reales, y la memoria de video que informa
  `nvidia-smi` y `mem_info_vram_total`.
- `pkexec ribbit ia instalar --progreso` desde el panel, con el diálogo de autorización de polkit.
- Lo visual del panel en Hyprland.
