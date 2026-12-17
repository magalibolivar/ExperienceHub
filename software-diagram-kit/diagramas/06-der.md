# Diagrama entidad-relación (DER)

> Ficha 06 de 12 · Tipo para los scripts: `er` · Ejemplo: [`examples/specs/06-der.json`](../examples/specs/06-der.json)

## 1. Objetivo y propósito
Describir la estructura de la base de datos: tablas (o colecciones), columnas, tipos, claves primarias, foráneas y únicas, y la cardinalidad de cada relación.

## 2. Cuándo utilizarlo
- Al diseñar la base de datos de un sistema nuevo.
- Para documentar la base de un sistema existente (a partir del esquema real).
- Para explicar qué tablas usa cada proceso o caso de uso (un DER parcial por proceso).

**Cuándo no:**
- Para hablar con usuarios del negocio (usá el modelo conceptual).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Modelo conceptual y reglas de negocio (para deducir cardinalidades y obligatoriedad). |
| Código fuente | Entidades del ORM, migraciones o scripts de creación. |
| Base de datos | El esquema real: tablas, columnas, tipos, nulos, PK, FK, índices únicos. Es la fuente preferida si la base existe. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama entidad-relación (der) claro, correcto y listo para incluir en la documentación de un proyecto.

## Contexto del proyecto
- Sistema: {{NOMBRE_DEL_SISTEMA}}
- Qué hace, en una o dos frases: {{DESCRIPCION_DEL_SISTEMA}}
- Alcance de este diagrama: {{ALCANCE}} (todo el sistema, un módulo, un proceso o un caso de uso)
- Etapa del proyecto: {{ETAPA}} (análisis inicial / diseño / implementado)
- Público: {{PUBLICO}} (docentes, usuarios de negocio, equipo técnico…)
- Idioma de las etiquetas: {{IDIOMA | español}}
(Si completaste la plantilla de contexto del proyecto, pegala acá en lugar de este bloque.)

## Fuentes
Tipo de fuentes que te paso: {{TIPO_DE_FUENTES}} (documentación funcional, requisitos, código fuente, esquema de base de datos o una combinación).
Si se contradicen, la prioridad es: {{PRIORIDAD | código y esquema real > documentación aprobada > borradores > supuestos}}.

<fuentes>
{{PEGAR_ACA_LAS_FUENTES}}
</fuentes>

Qué tomar de cada tipo de fuente:
- Documentación: Modelo conceptual y reglas de negocio (para deducir cardinalidades y obligatoriedad).
- Código fuente: Entidades del ORM, migraciones o scripts de creación.
- Base de datos: El esquema real: tablas, columnas, tipos, nulos, PK, FK, índices únicos. Es la fuente preferida si la base existe.

## Qué tenés que dibujar
- Cada tabla como una caja con encabezado de color fuerte y una fila por columna: nombre, tipo y marca de clave (PK, FK, UK).
- Columnas que aceptan nulos marcadas (por ejemplo con «?» después del tipo).
- Relaciones entre la tabla referenciada y la que tiene la FK, con la cardinalidad en ambos extremos (1, 0..1, 0..*, 1..*) o en notación pata de gallo.
- Un verbo opcional en cada relación para leerla como regla de negocio.
- Enumeraciones o tablas de dominio y reglas de integridad importantes, debajo del diagrama.

## Reglas de notación
- Toda FK apunta a una PK o a una clave única de la tabla referenciada.
- La cardinalidad del lado de la FK es «0..*» salvo que la FK sea única (entonces «0..1»).
- Si la FK acepta nulos, el lado referenciado es «0..1»; si no, «1».
- Las tablas intermedias de relaciones muchos a muchos se dibujan como tablas.
- Si la base existe, el DER se genera del esquema real; nada inventado ni omitido sin aviso.

## Criterios de diseño de este diagrama
- Encabezado de tabla con color de acento fuerte y texto blanco; insignias PK, FK y UK de colores distintos.
- Relaciones con líneas ortogonales; las multiplicidades en el color de acento junto a cada extremo.
- Tablas relacionadas cerca; tablas sueltas agrupadas en una grilla aparte.
- Para bases grandes: un DER general resumido (solo PK y FK) y DER parciales completos por proceso.

## Estilo visual
Si te adjunto una guía de identidad visual, usala. Si no, usá estos valores:
- Fuente {{FUENTE | Inter}}. Título 26 px en negrita; subtítulo 14 px en gris; texto de cajas 13–14 px; etiquetas de líneas 12 px.
- Colores: texto #2B2B2B · texto secundario #5F5B56 · líneas #7A736B · acento {{COLOR_ACENTO | #AC421D}} · encabezados #F8E1D6 · relleno de cajas #FDF3EE · bordes #EDC6B4 · encabezado de tablas #C4512B · notas #E4F0DC con texto #2F4A22 · fondo #FFFFFF.
- Formas con esquinas redondeadas (radio 12 px), trazos de 1,5 a 2 px, sin sombras, degradés ni íconos decorativos.
- Margen de 48 px y al menos 40 px entre elementos. Ninguna línea cruza un texto ni atraviesa una caja.
- Tiene que leerse impreso en blanco y negro: ningún significado depende solo del color.

## Qué tenés que entregar
1. Un artboard en Claude Design llamado «{{CODIGO}} – {{TITULO}}», de {{ANCHO | 1600}} px de ancho y el alto que haga falta, con el diagrama dibujado como SVG vectorial editable: textos como texto, nada rasterizado.
2. Arriba del diagrama, el título «{{TITULO}}» y el subtítulo «{{SUBTITULO}}».
3. En el chat, después del diagrama:
   - los supuestos (todo lo que no salió textualmente de las fuentes);
   - las contradicciones o dudas que encontraste entre las fuentes;
   - la verificación de abajo, punto por punto, con ✔ o ✘.

No inventes nombres. Si las fuentes incluyen código o un esquema de base de datos, copiá los nombres exactos (mayúsculas, acentos y abreviaturas incluidos). Si falta un dato, marcalo como supuesto o preguntame antes de dibujar.

## Verificación antes de entregar
- [ ] Cada tabla y columna existe en el esquema real (si la base existe).
- [ ] Todas las FK tienen su relación dibujada y apuntan a la tabla correcta.
- [ ] Las cardinalidades son coherentes con la nulabilidad y la unicidad de la FK.
- [ ] Las columnas obligatorias y opcionales están diferenciadas.
- [ ] Los nombres de tablas coinciden con las entidades del diagrama de clases y los conceptos del modelo conceptual.
````

## 5. Reglas de modelado y notación
- Toda FK apunta a una PK o a una clave única de la tabla referenciada.
- La cardinalidad del lado de la FK es «0..*» salvo que la FK sea única (entonces «0..1»).
- Si la FK acepta nulos, el lado referenciado es «0..1»; si no, «1».
- Las tablas intermedias de relaciones muchos a muchos se dibujan como tablas.
- Si la base existe, el DER se genera del esquema real; nada inventado ni omitido sin aviso.

## 6. Criterios de diseño visual
- Encabezado de tabla con color de acento fuerte y texto blanco; insignias PK, FK y UK de colores distintos.
- Relaciones con líneas ortogonales; las multiplicidades en el color de acento junto a cada extremo.
- Tablas relacionadas cerca; tablas sueltas agrupadas en una grilla aparte.
- Para bases grandes: un DER general resumido (solo PK y FK) y DER parciales completos por proceso.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Esquema de la biblioteca: Socio, Libro, Ejemplar (FK a Libro), Préstamo (FK a Socio y a Ejemplar, fecha de devolución opcional) y Multa (FK única a Préstamo); enumeración EstadoEjemplar.

**Resultado esperado:** Cinco tablas con insignias de clave, relaciones Socio 1 — 0..* Préstamo, Ejemplar 1 — 0..* Préstamo, Libro 1 — 0..* Ejemplar y Préstamo 1 — 0..1 Multa, y la enumeración debajo.

![Diagrama entidad-relación (DER) de ejemplo](../examples/output/06-der.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/06-der.json`](../examples/specs/06-der.json); el SVG editable, en [`examples/output/06-der.svg`](../examples/output/06-der.svg).

## 8. Checklist de validación
- [ ] Cada tabla y columna existe en el esquema real (si la base existe).
- [ ] Todas las FK tienen su relación dibujada y apuntan a la tabla correcta.
- [ ] Las cardinalidades son coherentes con la nulabilidad y la unicidad de la FK.
- [ ] Las columnas obligatorias y opcionales están diferenciadas.
- [ ] Los nombres de tablas coinciden con las entidades del diagrama de clases y los conceptos del modelo conceptual.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Dibujar el DER de memoria y no del esquema. | Exportá el esquema (INFORMATION_SCHEMA, migraciones o el ORM) y generá desde ahí. |
| Cardinalidades que contradicen las restricciones (FK obligatoria dibujada como 0..1). | Derivá la cardinalidad de NULL/NOT NULL y de los índices únicos. |
| Mostrar tablas técnicas en todos los DER parciales (auditoría, logs). | Incluí solo las tablas que el proceso usa. |
| Relaciones muchos a muchos sin tabla intermedia en un DER físico. | Dibujá la tabla intermedia con sus dos FK. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `er` (ver [especificaciones](../guias/especificaciones-json.md#er)) y ejecutá:

```bash
python -m sdkit render mi-der.json -o salida/
```

---
[← Modelo conceptual (modelo de dominio)](05-modelo-conceptual.md) · [Índice](../README.md#diagramas) · [Diagrama de roles y responsabilidades →](07-roles.md)
