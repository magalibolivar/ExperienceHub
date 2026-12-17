"""Pruebas básicas: todos los ejemplos se construyen, los errores se informan y la verificación detecta faltantes."""
import glob
import json
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "scripts"))

from sdkit.builders import BUILDERS, SpecError, build  # noqa: E402
from sdkit.verify import verify  # noqa: E402

SPECS = sorted(glob.glob(os.path.join(HERE, "..", "examples", "specs", "*.json")))


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


class Ejemplos(unittest.TestCase):
    def test_hay_un_ejemplo_por_tipo(self):
        tipos = {load(p)["type"] for p in SPECS}
        self.assertEqual(tipos, set(BUILDERS))

    def test_todos_los_ejemplos_se_construyen(self):
        for p in SPECS:
            with self.subTest(spec=os.path.basename(p)):
                svg, w, h = build(load(p))
                self.assertTrue(svg.strip())
                self.assertGreater(w, 0)
                self.assertGreater(h, 0)


class Errores(unittest.TestCase):
    def test_tipo_desconocido(self):
        with self.assertRaises(SpecError):
            build({"type": "nada"})

    def test_referencia_inexistente(self):
        with self.assertRaises(SpecError):
            build({"type": "usecase", "actors": [{"id": "a"}], "usecases": [{"id": "u"}],
                   "relations": [{"from": "a", "to": "zzz"}]})


class Verificacion(unittest.TestCase):
    def test_detecta_metodos_faltantes(self):
        spec = {"type": "sequence", "participants": [{"id": "A"}, {"id": "B", "name": "Servicio"}],
                "steps": [{"from": "A", "to": "B", "text": "existe(x)"}, {"from": "A", "to": "B", "text": "inventado()"}]}
        with tempfile.TemporaryDirectory() as d:
            with open(os.path.join(d, "s.py"), "w") as f:
                f.write("def existe(x):\n    return x\n")
            ok, missing = verify(spec, d)
        self.assertEqual(ok, ["Servicio.existe()"])
        self.assertEqual(missing, ["Servicio.inventado()"])


if __name__ == "__main__":
    unittest.main()
