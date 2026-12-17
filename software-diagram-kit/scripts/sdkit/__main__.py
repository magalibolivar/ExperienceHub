"""Línea de comandos.

    python -m sdkit render examples/specs/*.json -o salida/ [--theme terracota] [--no-png]
    python -m sdkit check  examples/specs/*.json
    python -m sdkit verify examples/specs/03-secuencia.json --src ruta/al/codigo
    python -m sdkit types
"""
import argparse
import glob
import json
import os
import sys

from . import theme
from .builders import BUILDERS, SpecError, build
from .core import export, png_batch


def _load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def _expand(patterns):
    out = []
    for p in patterns:
        out += sorted(glob.glob(p)) or [p]
    return out


def main(argv=None):
    ap = argparse.ArgumentParser(prog="sdkit", description="Genera diagramas de ingeniería de software a partir de especificaciones JSON.")
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("render", help="genera SVG, HTML y PNG")
    r.add_argument("specs", nargs="+")
    r.add_argument("-o", "--out", default="salida")
    r.add_argument("--theme", default=None, help="nombre de un tema de themes/ o ruta a un JSON")
    r.add_argument("--no-png", action="store_true", help="no generar PNG (no requiere Playwright)")
    c = sub.add_parser("check", help="valida las especificaciones sin dibujar")
    c.add_argument("specs", nargs="+")
    v = sub.add_parser("verify", help="contrasta secuencia, clases o DER con el código fuente")
    v.add_argument("specs", nargs="+")
    v.add_argument("--src", required=True, help="carpeta con el código fuente o los scripts SQL")
    v.add_argument("--ext", default=None, help="extensiones a leer, separadas por coma (ej.: .cs,.sql)")
    sub.add_parser("types", help="lista los tipos de diagrama")
    a = ap.parse_args(argv)

    if a.cmd == "types":
        print("\n".join(BUILDERS))
        return 0

    files = _expand(a.specs)
    if a.cmd == "verify":
        from .verify import verify, DEFAULT_EXT
        exts = tuple(x.strip() for x in a.ext.split(",")) if a.ext else DEFAULT_EXT
        bad = 0
        for path in files:
            try:
                ok, missing = verify(_load(path), a.src, exts)
            except ValueError as e:
                print(f"OMITIDO {path}: {e}")
                continue
            print(f"{path}: {len(ok)} encontrados, {len(missing)} sin encontrar")
            for m in missing:
                print(f"   FALTA  {m}")
            bad += len(missing)
        return 1 if bad else 0
    errors = 0
    htmls = []
    if a.cmd == "render":
        theme.load(a.theme)
    for path in files:
        try:
            spec = _load(path)
            svg, W, H = build(spec)
            if a.cmd == "check":
                print(f"OK      {path}")
                continue
            name = spec.get("output") or os.path.splitext(os.path.basename(path))[0]
            outs = export(svg, W, H, os.path.join(a.out, name), spec.get("title"), spec.get("subtitle"), png=False)
            htmls.append(outs[1])
            print(f"OK      {path} -> {name}.svg")
        except (SpecError, json.JSONDecodeError, KeyError, RuntimeError) as e:
            errors += 1
            msg = f"falta la clave {e}" if isinstance(e, KeyError) else str(e)
            print(f"ERROR   {path}: {msg}", file=sys.stderr)
    if a.cmd == "render" and htmls and not a.no_png:
        if png_batch(htmls):
            print(f"PNG     {len(htmls)} imagen(es) en {a.out}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
