# sdkit · generador de diagramas desde JSON

Paquete de Python que dibuja los 12 tipos de diagrama del kit a partir de [especificaciones JSON](../guias/especificaciones-json.md), con la [identidad visual](../guias/identidad-visual.md) del kit o con un tema propio. Genera **SVG** (editable), **HTML** y **PNG** a 2×.

Es una versión generalizada de los scripts con los que se produjeron los diagramas del proyecto donde nació este kit. Se quitó todo lo específico de ese proyecto (nombres, rutas, datos y reglas propias) y se agregaron los tipos que faltaban: estados, componentes, arquitectura y despliegue.

## Requisitos
- Python 3.9 o superior.
- [Graphviz](https://graphviz.org/download/) instalado, con el comando `dot` en el PATH.
- `pip install -r requirements.txt`. Pillow mide el texto; Playwright exporta los PNG. Después de instalar Playwright, ejecutá `python -m playwright install chromium`.
- Opcional: la fuente [Inter](https://rsms.me/inter/) instalada. Sin ella se usa una estimación del ancho del texto y el navegador elige una sans serif.

## Uso
Desde esta carpeta (`scripts/`):

```bash
python -m sdkit types                                     # lista los tipos
python -m sdkit check  ../examples/specs/*.json           # valida sin dibujar
python -m sdkit render ../examples/specs/*.json -o salida # genera SVG, HTML y PNG
python -m sdkit render mi-diagrama.json -o salida --theme azul
python -m sdkit render mi-diagrama.json -o salida --theme ruta/mi-tema.json --no-png
python -m sdkit verify specs/*.json --src ../mi-sistema/src --ext .cs,.sql
```

Para usarlo desde otra carpeta, agregá `scripts/` al `PYTHONPATH`, o copiá la carpeta `sdkit/` a tu proyecto.

## Verificación contra el código
`verify` contrasta las especificaciones con el código fuente, en cualquier lenguaje:
- **sequence:** cada mensaje con forma `operacion(...)` tiene una definición `operacion(` en el código;
- **class:** cada clase, interfaz o enum está declarada, y cada método existe;
- **er:** cada tabla y columna aparece en los scripts SQL o en las migraciones.

Es una búsqueda por texto: detecta nombres inventados, renombrados o mal escritos, pero no reemplaza la revisión humana. Devuelve código de salida 1 si falta algo, así se puede usar en integración continua.

## Uso como biblioteca
```python
import sys; sys.path.insert(0, "scripts")
from sdkit import theme
from sdkit.builders import build
from sdkit.core import export

theme.load("azul")
svg, w, h = build({"type": "ibo", "inputs": ["Pedido"], "behavior": ["Validar"], "outputs": ["Pedido aprobado"]})
export(svg, w, h, "salida/mi-proceso", title="Aprobación de pedidos", subtitle="Entrada, comportamiento y salida")
```

## Estructura
| Módulo | Contenido |
|---|---|
| `theme.py` | Paleta por roles, tipografía y carga de temas JSON. |
| `core.py` | Medición de texto, primitivas SVG (texto, flechas, actor, nota), exportación a SVG, HTML y PNG. |
| `graph.py` | Motor de grafos: nodos medidos, layout con Graphviz y dibujo propio de cajas, relaciones, multiplicidades y grupos. |
| `seq.py` | Parser de secuencias (subconjunto de PlantUML y Mermaid) y layout propio. |
| `activity.py` | Actividad con carriles en grilla y ruteo ortogonal. |
| `builders.py` | Un constructor por tipo de diagrama y la validación de referencias. |
| `verify.py` | Verificación de trazabilidad contra el código. |
| `__main__.py` | Línea de comandos. |

## Agregar un tipo de diagrama
1. Escribí una función `mi_tipo(spec) -> (svg, ancho, alto)` en `builders.py`. Reutilizá los nodos de `graph.py` y `layout()` siempre que puedas.
2. Registrala en `BUILDERS`.
3. Documentá el formato en `guias/especificaciones-json.md`.
4. Agregá un ejemplo en `examples/specs/` y una ficha en `diagramas/`.
5. Corré `python -m unittest discover -s ../tests`.
