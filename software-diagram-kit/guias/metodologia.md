# Metodología de generación y validación

El método tiene seis pasos. Sirve para cualquier dominio, lenguaje, arquitectura, base de datos o metodología de desarrollo, y en cualquier etapa: desde una idea en un documento hasta un sistema en producción. Lo que cambia según la etapa es la **fuente de verdad**, no el método.

```
1 Contexto → 2 Inventario → 3 Modelo común → 4 Generación → 5 Validación → 6 Mantenimiento
                                   ↑                                │
                                   └────────── corregir ────────────┘
```

## 1. Contexto
Completá la [plantilla de contexto](../plantillas/contexto-del-proyecto.md). Lo mínimo es identificación, alcance, público y roles. Elegí la **prioridad de las fuentes** antes de empezar:

| Etapa | Fuente de verdad | Las demás sirven para |
|---|---|---|
| Análisis inicial | Documentación y requisitos aprobados | — |
| Diseño | Documentación + decisiones de diseño | Validar con prototipos |
| En desarrollo | Código y esquema donde ya existan; documentación para lo que falta | Detectar desvíos |
| Implementado | Código fuente y esquema real de la base | Explicar el porqué (la documentación) |

> Regla de oro: **si el sistema existe, el diagrama describe lo que hace el código, no lo que decía el documento.** Si el documento y el código no coinciden, se corrige el diagrama (y se avisa), no el código.

## 2. Inventario
Decidí qué diagramas hacen falta según la pregunta que tiene que responder cada uno:

| Pregunta | Diagrama |
|---|---|
| ¿Quién participa y qué responsabilidad tiene? | [Roles y responsabilidades](../diagramas/07-roles.md) |
| ¿Qué recibe y qué produce un proceso? | [Entrada, comportamiento y salida](../diagramas/08-entrada-comportamiento-salida.md) |
| ¿Qué puede hacer cada actor con el sistema? | [Casos de uso](../diagramas/01-casos-de-uso.md) |
| ¿En qué orden se hacen los pasos y quién los hace? | [Actividad](../diagramas/02-actividad.md) |
| ¿Qué conceptos maneja el negocio? | [Modelo conceptual](../diagramas/05-modelo-conceptual.md) |
| ¿Por qué situaciones pasa una entidad? | [Estados](../diagramas/09-estados.md) |
| ¿Cómo colaboran los objetos en un caso de uso? | [Secuencia](../diagramas/03-secuencia.md) |
| ¿Cómo está estructurado el código? | [Clases](../diagramas/04-clases.md) |
| ¿Cómo se guardan los datos? | [DER](../diagramas/06-der.md) |
| ¿En qué módulos se divide y de qué depende cada uno? | [Componentes](../diagramas/10-componentes.md) |
| ¿Cómo está organizado el sistema a alto nivel? | [Arquitectura](../diagramas/11-arquitectura.md) |
| ¿Dónde se instala y cómo se comunica? | [Despliegue](../diagramas/12-despliegue.md) |

Para cada diagrama anotá: **código, nombre, alcance, fuente principal y público**. Un buen esquema de códigos es el de la documentación (por ejemplo `N01` para procesos, `CU03` para casos de uso, `T02` para módulos técnicos). Así cada imagen se puede citar.

**Granularidad.** Un diagrama general por tipo y uno por unidad (proceso, caso de uso, módulo). Si un diagrama no entra en una pantalla con letra legible, se divide.

## 3. Modelo común (antes de dibujar)
El error más común de un conjunto de diagramas es que se contradicen: el actor se llama distinto en cada uno, una tabla no coincide con su clase, un método de la secuencia no existe. Se evita armando primero un **glosario único**:

- actores y roles;
- procesos y casos de uso (código + nombre);
- conceptos y entidades;
- clases, interfaces y operaciones;
- tablas y columnas;
- estados;
- componentes, nodos y artefactos.

Cada elemento lleva su **fuente**: `[doc]`, `[código]`, `[BD]` o `[supuesto]`. Los supuestos se revisan con alguien antes de darlos por buenos.

### Cómo extraer el modelo de cada fuente
| Fuente | Técnica |
|---|---|
| Documentación y requisitos | Sustantivos → conceptos y entidades; verbos → casos de uso y acciones; condiciones («si…», «solo cuando…») → decisiones, guardas y reglas; responsables → roles. |
| Código fuente | Puntos de entrada (pantallas, controladores, endpoints, comandos) → casos de uso y primer participante de la secuencia; cadena de llamadas → secuencia; declaraciones → clases; proyectos y referencias → componentes; enums de estado → estados; archivos de despliegue → despliegue. |
| Esquema de base de datos | `INFORMATION_SCHEMA`, el catálogo del motor, migraciones u ORM → tablas, columnas, tipos, nulos, PK, FK y únicos → DER. Valores de las columnas de estado → estados. |
| Combinación | El código y la base dicen **qué** existe; la documentación dice **por qué** y **para qué**. Las diferencias entre ambos se listan como hallazgos. |

## 4. Generación
Hay dos caminos y se pueden combinar:

**A. Claude Design (recomendado para empezar).** Usá el prompt de la ficha de cada diagrama o el [prompt maestro](../prompts/00-prompt-maestro.md). Pegá el glosario del paso 3 como parte de las fuentes para que los nombres coincidan. Pedí un artboard por diagrama.

**B. Scripts (recomendado para conjuntos grandes y regeneración).** Escribí el modelo como especificaciones JSON ([formato](especificaciones-json.md)) y generá con `python -m sdkit render`. El resultado es idéntico cada vez y se regenera solo cuando cambia el modelo. Las especificaciones pueden escribirse a mano, pedírselas a Claude a partir de las fuentes o generarse con un script propio que lea el código o la base.

En los dos casos:
- Un archivo por diagrama, nombrado `código – título` (ej.: `CU03 – Registrar préstamo – Secuencia`).
- Carpetas que repiten la estructura del documento.
- SVG para editar y PNG a 2× para insertar en documentos.

## 5. Validación
Se valida en tres niveles, en este orden:

### Nivel 1 · Notación y legibilidad (cada diagrama)
La checklist de la ficha de cada tipo: flechas en el sentido correcto, multiplicidades, condiciones, nada cruza texto, se lee en blanco y negro.

### Nivel 2 · Consistencia cruzada (el conjunto)
| Verificación | Entre |
|---|---|
| Los mismos roles con el mismo nombre | Roles ↔ actores de casos de uso ↔ carriles de actividad |
| Cada caso de uso tiene su realización | Casos de uso ↔ actividad o secuencia |
| Cada mensaje es una operación existente | Secuencia ↔ clases |
| Las entidades coinciden | Modelo conceptual ↔ clases ↔ DER |
| Los estados coinciden | Estados ↔ enumeraciones o columnas de estado |
| Los componentes coinciden | Componentes ↔ arquitectura ↔ despliegue (artefactos) |
| Las salidas se producen | Entrada-comportamiento-salida ↔ acciones de actividad |

### Nivel 3 · Fidelidad con la fuente (si el sistema existe)
Se contrasta cada diagrama con el código y la base, no con la memoria:
- **Secuencia:** cada método dibujado existe en esa clase.
- **Clases:** cada clase, atributo y firma existe.
- **DER:** cada tabla, columna, clave y relación existe en el esquema instalado.
- **Pantallas o capturas:** tomadas del sistema en ejecución.

Los scripts incluyen una verificación automática por texto, independiente del lenguaje:

```bash
python -m sdkit verify specs/*.json --src ruta/al/codigo
```

Informa los métodos, clases, tablas o columnas que no encuentra. Cuando un diagrama no coincide con el código, **se corrige el diagrama**. Documentá la verificación en la carpeta: qué se contrastó, contra qué, cómo y con qué resultado. Es lo que le da credibilidad al conjunto.

## 6. Mantenimiento
- **Versioná las fuentes de los diagramas** (prompts usados, glosario, especificaciones JSON) junto con el código, no solo las imágenes.
- **Regenerá cuando cambie la fuente de verdad.** Un cambio en el código o en el esquema dispara la regeneración de los diagramas afectados y una nueva verificación.
- **Registrá los cambios** en el historial de versiones del documento.
- **Un diagrama viejo es peor que ninguno:** si no se va a mantener, mejor que no esté.

## Anexo: cómo pedirle a Claude que escriba las especificaciones JSON
```text
Leé las fuentes que te paso y escribí la especificación JSON del diagrama de {{TIPO}} según este formato: {{PEGAR_LA_SECCION_DEL_TIPO_DE especificaciones-json.md}}.
Usá exactamente los nombres de las fuentes; lo que no esté, marcalo con "[supuesto]" en el texto. Devolveme solo el JSON.
<fuentes>{{FUENTES}}</fuentes>
```
