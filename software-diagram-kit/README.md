# Software Diagram Kit

**Un kit abierto para generar diagramas de ingeniería de software con Claude Design**, a partir de documentación funcional, requisitos, código fuente, esquemas de base de datos o cualquier combinación de esas fuentes.

Sirve para cualquier sistema, sin importar el dominio, el lenguaje, el framework, la arquitectura, el motor de base de datos, la metodología de desarrollo, el tamaño o la etapa del proyecto, desde un análisis inicial hasta un sistema en producción. Está pensado para estudiantes, analistas, desarrolladores y arquitectos de software.

![Ejemplo: diagrama de secuencia generado con el kit](examples/output/03-secuencia.png)

## Qué incluye
- **12 fichas de diagrama**, cada una con su objetivo, cuándo usarlo, la información de entrada, un **prompt completo y parametrizable para Claude Design**, reglas de notación, criterios visuales, un ejemplo, una checklist de validación y los errores frecuentes.
- **Un prompt maestro** que arma el conjunto completo de diagramas de un sistema, consistentes entre sí.
- **Una plantilla universal de contexto del proyecto**, para que cualquier prompt entienda tu sistema.
- **Una guía de identidad visual personalizable**, con paleta por roles, tipografía y temas.
- **Una metodología de generación y validación** en seis pasos, que incluye la verificación de los diagramas contra el código.
- **Scripts en Python (`sdkit`)** que dibujan los 12 tipos a partir de JSON, con temas, exportación a SVG y PNG, y verificación automática contra el código fuente.

Cada prompt funciona solo: no hace falta descargar el resto del kit ni conocer otros proyectos.

## Inicio rápido (Claude Design)
1. Elegí el diagrama en el [índice](#diagramas).
2. Copiá el prompt de la sección 4 de la ficha.
3. Reemplazá los `{{MARCADORES}}`. Los que tienen `|` traen un valor por defecto, como `{{IDIOMA | español}}`.
4. Pegá tus fuentes entre `<fuentes>` y `</fuentes>`: requisitos, fragmentos de código, el script de la base o lo que tengas.
5. Enviá el prompt en Claude Design y revisá el resultado con la checklist de la ficha (sección 8).

Para todo el conjunto de un sistema, completá la [plantilla de contexto](plantillas/contexto-del-proyecto.md) y usá el [prompt maestro](prompts/00-prompt-maestro.md).

### Ejemplo de uso
Con el prompt de la ficha de **estados**, alcanza con completar:

```text
- Sistema: Gestor de turnos médicos
- Qué hace: permite a los pacientes pedir, reprogramar y cancelar turnos
- Alcance de este diagrama: la entidad Turno
- Etapa del proyecto: implementado
- Público: docentes de la materia
<fuentes>
enum EstadoTurno { Solicitado, Confirmado, Atendido, Ausente, Cancelado }
// TurnoService.cs: Confirmar() solo si está Solicitado; Cancelar() hasta 24 h antes; ...
</fuentes>
```

Claude Design devuelve el diagrama en un artboard editable, la lista de supuestos y la checklist marcada.

## Inicio rápido (scripts)
```bash
cd scripts
pip install -r requirements.txt && python -m playwright install chromium   # y Graphviz instalado
python -m sdkit render ../examples/specs/*.json -o salida
python -m sdkit verify ../examples/specs/03-secuencia.json --src ruta/a/tu/codigo
```
Más detalles en [`scripts/README.md`](scripts/README.md) y en el [formato de las especificaciones](guias/especificaciones-json.md).

## Diagramas
| # | Diagrama | Responde a… | Ejemplo |
|---|---|---|---|
| 01 | [Casos de uso](diagramas/01-casos-de-uso.md) | ¿Qué puede hacer cada actor con el sistema? | [PNG](examples/output/01-casos-de-uso.png) |
| 02 | [Actividad](diagramas/02-actividad.md) | ¿En qué orden se hacen los pasos y quién los hace? | [PNG](examples/output/02-actividad.png) |
| 03 | [Secuencia](diagramas/03-secuencia.md) | ¿Cómo colaboran los objetos en un caso de uso? | [PNG](examples/output/03-secuencia.png) |
| 04 | [Clases](diagramas/04-clases.md) | ¿Cómo está estructurado el código? | [PNG](examples/output/04-clases.png) |
| 05 | [Modelo conceptual](diagramas/05-modelo-conceptual.md) | ¿Qué conceptos maneja el negocio? | [PNG](examples/output/05-modelo-conceptual.png) |
| 06 | [Entidad-relación (DER)](diagramas/06-der.md) | ¿Cómo se guardan los datos? | [PNG](examples/output/06-der.png) |
| 07 | [Roles y responsabilidades](diagramas/07-roles.md) | ¿Quién participa y qué se entregan? | [PNG](examples/output/07-roles.png) |
| 08 | [Entrada, comportamiento y salida](diagramas/08-entrada-comportamiento-salida.md) | ¿Qué recibe y qué produce un proceso? | [PNG](examples/output/08-entrada-comportamiento-salida.png) |
| 09 | [Estados](diagramas/09-estados.md) | ¿Por qué situaciones pasa una entidad? | [PNG](examples/output/09-estados.png) |
| 10 | [Componentes](diagramas/10-componentes.md) | ¿En qué módulos se divide y de qué depende cada uno? | [PNG](examples/output/10-componentes.png) |
| 11 | [Arquitectura de software](diagramas/11-arquitectura.md) | ¿Cómo está organizado el sistema a alto nivel? | [PNG](examples/output/11-arquitectura.png) |
| 12 | [Despliegue](diagramas/12-despliegue.md) | ¿Dónde se instala y cómo se comunica? | [PNG](examples/output/12-despliegue.png) |

## Recursos
| Recurso | Para qué |
|---|---|
| [Prompt maestro](prompts/00-prompt-maestro.md) | Generar el conjunto completo y consistente de diagramas de un sistema. |
| [Plantilla de contexto del proyecto](plantillas/contexto-del-proyecto.md) | Describir el sistema una vez y reutilizarlo en todos los prompts. |
| [Metodología de generación y validación](guias/metodologia.md) | El método de seis pasos: contexto, inventario, modelo común, generación, validación y mantenimiento. |
| [Guía de identidad visual](guias/identidad-visual.md) | Paleta por roles, tipografía, formas y cómo crear un tema propio. |
| [Formato de especificaciones JSON](guias/especificaciones-json.md) | Describir diagramas como datos para generarlos con los scripts. |
| [Scripts `sdkit`](scripts/README.md) | Dibujar, validar y verificar diagramas desde la línea de comandos. |
| [Temas](themes) | `terracota` (por defecto), `azul` y `monocromo`. |
| [Ejemplos](examples) | Especificaciones y resultados de los 12 tipos para un dominio genérico (una biblioteca). |

## Cómo elegir el camino
| Situación | Recomendado |
|---|---|
| Un diagrama puntual, rápido | Prompt de la ficha en Claude Design |
| Todos los diagramas de un trabajo práctico o un proyecto | Plantilla de contexto + prompt maestro |
| Muchos diagramas que hay que regenerar cuando cambia el código | Especificaciones JSON + `sdkit render` + `sdkit verify` |
| Ajustar a mano el resultado final | SVG generado por los scripts o artboard de Claude Design |

## Principios del kit
1. **Fuente de verdad explícita.** Si el sistema existe, los diagramas describen lo que hace el código y lo que tiene la base, no lo que decía un documento viejo.
2. **Sin nombres inventados.** Lo que no sale de las fuentes se marca como supuesto.
3. **Un modelo común.** Todos los diagramas usan el mismo glosario y se validan entre sí.
4. **Una identidad visual.** El mismo estilo en todo el conjunto; legible también en blanco y negro.
5. **Verificable.** Cada diagrama tiene una checklist, y el conjunto se contrasta con el código.

## Estructura de carpetas
```
software-diagram-kit/
├── README.md                     ← este archivo
├── diagramas/                    ← 12 fichas, una por tipo, cada una con su prompt
│   ├── 01-casos-de-uso.md
│   ├── …
│   └── 12-despliegue.md
├── prompts/
│   └── 00-prompt-maestro.md      ← conjunto completo de diagramas
├── plantillas/
│   └── contexto-del-proyecto.md  ← plantilla universal de contexto
├── guias/
│   ├── metodologia.md            ← generación y validación
│   ├── identidad-visual.md       ← estilo y personalización
│   └── especificaciones-json.md  ← formato de entrada de los scripts
├── themes/                       ← temas de color (JSON)
├── scripts/
│   ├── README.md
│   ├── requirements.txt
│   └── sdkit/                    ← generador en Python
├── examples/
│   ├── specs/                    ← 12 especificaciones de ejemplo
│   └── output/                   ← resultados en SVG y PNG
├── tests/                        ← pruebas de los scripts
├── CONTRIBUTING.md
├── CHANGELOG.md
└── LICENSE
```

## Contribuir
Las mejoras son bienvenidas: nuevos tipos de diagrama, temas, traducciones de las fichas, ejemplos de otros dominios y mejoras en los layouts. Leé [CONTRIBUTING.md](CONTRIBUTING.md).

## Licencia
[MIT](LICENSE). Podés usar, copiar, modificar y distribuir el kit, también con fines comerciales, manteniendo el aviso de copyright.
