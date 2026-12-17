"""Verificación de trazabilidad contra el código fuente, independiente del lenguaje.

Comprueba que lo dibujado exista en el código:
- secuencia: cada mensaje con forma «metodo(...)» tiene una definición «metodo(» en algún archivo fuente;
- clases: cada clase, interfaz o enumeración aparece declarada («class X», «interface X», «enum X», …);
- DER: cada tabla y columna aparece en los scripts SQL o en las migraciones (búsqueda de texto).

Es una verificación heurística por texto: no reemplaza la revisión humana, pero detecta enseguida
nombres inventados, renombrados o con errores de tipeo.
"""
import os
import re

from . import seq as _seq
from .builders import _steps_to_puml

DEFAULT_EXT = (".cs", ".java", ".kt", ".py", ".js", ".ts", ".tsx", ".jsx", ".go", ".rb", ".php", ".swift",
               ".cpp", ".cc", ".c", ".h", ".hpp", ".scala", ".vb", ".rs", ".dart", ".sql")
SKIP_DIRS = {".git", "node_modules", "bin", "obj", "dist", "build", "target", "__pycache__", ".venv", "venv"}
_DECL = r"(class|interface|enum|struct|record|trait|protocol|type|object)"


def _read_sources(root, exts):
    corpus = []
    for d, dirs, files in os.walk(root):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
        for f in files:
            if f.lower().endswith(exts):
                try:
                    with open(os.path.join(d, f), encoding="utf-8", errors="ignore") as fh:
                        corpus.append(fh.read())
                except OSError:
                    pass
    return "\n".join(corpus)


def _messages(spec):
    if "source" in spec:
        src = spec["source"]
    else:
        lines = [f'{p.get("kind", "participant")} "{p.get("name", p["id"])}" as {p["id"]}' for p in spec.get("participants", [])]
        _steps_to_puml(spec.get("steps", []), lines)
        src = "\n".join(lines)
    m = _seq.parse(src)
    out = []
    def walk(items):
        for it in items:
            if it["t"] == "msg" and not it["ret"]:
                out.append(it)
            elif it["t"] == "frag":
                for s in it["sections"]:
                    walk(s["body"])
    walk(m["items"])
    return m, out


def verify(spec, root, exts=DEFAULT_EXT):
    """Devuelve (verificados, faltantes) como listas de textos."""
    code = _read_sources(root, tuple(exts))
    ok, missing = [], []
    t = spec.get("type")
    if t == "sequence":
        m, msgs = _messages(spec)
        for it in msgs:
            mm = re.match(r"^\s*([A-Za-z_][\w]*)\s*\(", it["text"])
            if not mm:
                continue          # mensaje en lenguaje natural: no se verifica
            name = mm.group(1)
            target = m["parts"].get(it["b"], {}).get("label", it["b"])
            label = f"{target}.{name}()"
            if re.search(r"\b" + re.escape(name) + r"\s*(<[^>]*>)?\s*\(", code):
                ok.append(label)
            else:
                missing.append(label)
    elif t == "class":
        for c in spec.get("classes", []):
            name = re.sub(r"<.*", "", c.get("name", c["id"])).strip()
            if re.search(_DECL + r"\s+" + re.escape(name) + r"\b", code):
                ok.append(name)
            else:
                missing.append(name)
            for meth in c.get("methods", []):
                mm = re.search(r"([A-Za-z_]\w*)\s*\(", meth)
                if mm:
                    lab = f"{name}.{mm.group(1)}()"
                    (ok if re.search(r"\b" + re.escape(mm.group(1)) + r"\s*\(", code) else missing).append(lab)
    elif t == "er":
        low = code.lower()
        for tb in spec.get("tables", []):
            (ok if re.search(r"\b" + re.escape(tb["name"].lower()) + r"\b", low) else missing).append(tb["name"])
            for c in tb.get("columns", []):
                lab = f'{tb["name"]}.{c["name"]}'
                (ok if re.search(r"\b" + re.escape(c["name"].lower()) + r"\b", low) else missing).append(lab)
    else:
        raise ValueError(f"La verificación contra el código no aplica al tipo «{t}» (sí a sequence, class y er).")
    return ok, missing
