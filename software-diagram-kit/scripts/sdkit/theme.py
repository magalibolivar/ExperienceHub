"""Identidad visual: paleta, tipografía y medidas. Se personaliza con un archivo JSON (ver themes/)."""
import json
import os

# Paleta por defecto ("terracota"). Las claves son roles semánticos, no colores sueltos:
# cambiar un valor cambia ese rol en todos los diagramas.
DEFAULT = {
    "name": "terracota",
    "font_family": "Inter",
    "font_file": None,          # ruta a un .ttf para medir texto; si falta se busca en el sistema
    "colors": {
        "ink": "#2B2B2B",        # texto principal
        "sub": "#5F5B56",        # texto secundario (subtítulos, etiquetas de flechas)
        "line": "#7A736B",       # líneas y bordes de flechas
        "flow": "#8C857D",       # flujo de control en actividad
        "accent": "#AC421D",     # títulos de cajas, carriles y multiplicidades
        "hdr": "#F8E1D6",        # encabezado de cajas
        "act": "#FDF3EE",        # relleno de acciones, casos de uso y cajas
        "bd": "#EDC6B4",         # borde de cajas
        "lane": "#EFE4DC",       # bordes de carriles y grupos
        "alt": "#FBF7F4",        # relleno alternado de carriles
        "tbl": "#C4512B",        # encabezado de tablas (DER) y numeración de mensajes
        "tblText": "#FFFFFF",    # texto sobre el encabezado de tablas
        "grey": "#EDEAE6",       # pestañas de fragmentos, enumeraciones
        "dash": "#BDB3A8",       # líneas punteadas (vida, fragmentos, reglas)
        "noteBg": "#E4F0DC",     # notas
        "noteFold": "#B9D3A6",
        "noteTx": "#2F4A22",
        "noteLn": "#7FA563",
        "bg": "#FFFFFF",         # fondo
    },
    "radius": 12,
    "title_size": 26,
    "subtitle_size": 14,
    "padding": 48,
    "scale": 2,                 # densidad del PNG
}

C = dict(DEFAULT["colors"])
T = {k: v for k, v in DEFAULT.items() if k != "colors"}


def load(path_or_name=None):
    """Aplica un tema. Acepta una ruta a JSON o el nombre de un tema incluido en themes/."""
    if not path_or_name:
        return
    path = path_or_name
    if not os.path.exists(path):
        here = os.path.join(os.path.dirname(__file__), "..", "..", "themes", f"{path_or_name}.json")
        path = os.path.normpath(here)
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    C.update(data.get("colors", {}))
    for k, v in data.items():
        if k != "colors":
            T[k] = v
