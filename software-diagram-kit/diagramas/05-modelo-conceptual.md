# Modelo conceptual (modelo de dominio)

> Ficha 05 de 12 · Tipo para los scripts: `conceptual` · Ejemplo: [`examples/specs/05-modelo-conceptual.json`](../examples/specs/05-modelo-conceptual.json)

## 1. Objetivo y propósito
Representar los conceptos del negocio y cómo se relacionan, con el vocabulario del usuario y sin decisiones técnicas. Es la base común para el diagrama de clases y el DER.

## 2. Cuándo utilizarlo
- En el análisis, antes de diseñar clases o tablas.
- Para validar el vocabulario y las reglas del dominio con usuarios o docentes.
- Para explicar un proceso de negocio a alguien que no programa.

**Cuándo no:**
- Para documentar el diseño del software (usá clases) o la base (usá DER).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Descripción del negocio, procesos, reglas, glosario y requisitos. |
| Código fuente | Solo como apoyo: las entidades del dominio sugieren conceptos, pero hay que traducirlas al lenguaje del negocio. |
| Base de datos | Solo como apoyo: las tablas principales sugieren conceptos; ignorá tablas técnicas (auditoría, sesiones, permisos). |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un modelo conceptual (modelo de dominio) claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Descripción del negocio, procesos, reglas, glosario y requisitos.
- Código fuente: Solo como apoyo: las entidades del dominio sugieren conceptos, pero hay que traducirlas al lenguaje del negocio.
- Base de datos: Solo como apoyo: las tablas principales sugieren conceptos; ignorá tablas técnicas (auditoría, sesiones, permisos).

## Qué tenés que dibujar
- Cada concepto como una caja con su nombre en singular y sus atributos de negocio, sin tipos de datos.
- Asociaciones con un verbo que se lee de izquierda a derecha o de arriba hacia abajo («Socio solicita Préstamo»).
- Multiplicidades en ambos extremos.
- Generalizaciones cuando hay tipos de un mismo concepto (ej.: Socio estudiante y Socio docente).

## Reglas de notación
- Sin métodos, sin visibilidad, sin tipos de datos y sin claves.
- Sin conceptos técnicos (pantallas, repositorios, controladores, DTO).
- Un atributo que tiene su propia identidad o sus propios atributos es un concepto, no un atributo.
- Cada asociación tiene un nombre (verbo) que expresa una regla de negocio.

## Criterios de diseño de este diagrama
- Cajas simples con encabezado de color y atributos en texto normal.
- Verbos en cursiva sobre la línea y multiplicidades en el color de acento junto a cada extremo.
- Distribución de izquierda a derecha siguiendo el flujo del negocio (quien inicia, qué genera).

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
- [ ] Ningún concepto tiene métodos, tipos de datos ni claves.
- [ ] Todas las asociaciones tienen verbo y multiplicidades.
- [ ] Los nombres son los del glosario del negocio.
- [ ] Cada regla de negocio relevante se puede leer en alguna asociación o atributo.
- [ ] Los conceptos coinciden con las entidades del diagrama de clases y las tablas del DER (aunque estos agreguen detalle técnico).
````

## 5. Reglas de modelado y notación
- Sin métodos, sin visibilidad, sin tipos de datos y sin claves.
- Sin conceptos técnicos (pantallas, repositorios, controladores, DTO).
- Un atributo que tiene su propia identidad o sus propios atributos es un concepto, no un atributo.
- Cada asociación tiene un nombre (verbo) que expresa una regla de negocio.

## 6. Criterios de diseño visual
- Cajas simples con encabezado de color y atributos en texto normal.
- Verbos en cursiva sobre la línea y multiplicidades en el color de acento junto a cada extremo.
- Distribución de izquierda a derecha siguiendo el flujo del negocio (quien inicia, qué genera).

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Biblioteca: un socio solicita préstamos; cada préstamo incluye un ejemplar; un libro tiene uno o más ejemplares; un socio puede reservar libros; un préstamo puede generar una multa.

**Resultado esperado:** Seis conceptos (Socio, Préstamo, Ejemplar, Libro, Reserva, Multa) con atributos de negocio y seis asociaciones con verbo y multiplicidades.

![Modelo conceptual (modelo de dominio) de ejemplo](../examples/output/05-modelo-conceptual.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/05-modelo-conceptual.json`](../examples/specs/05-modelo-conceptual.json); el SVG editable, en [`examples/output/05-modelo-conceptual.svg`](../examples/output/05-modelo-conceptual.svg).

## 8. Checklist de validación
- [ ] Ningún concepto tiene métodos, tipos de datos ni claves.
- [ ] Todas las asociaciones tienen verbo y multiplicidades.
- [ ] Los nombres son los del glosario del negocio.
- [ ] Cada regla de negocio relevante se puede leer en alguna asociación o atributo.
- [ ] Los conceptos coinciden con las entidades del diagrama de clases y las tablas del DER (aunque estos agreguen detalle técnico).

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Copiar el DER y llamarlo modelo conceptual. | Sacá claves, tipos y tablas intermedias técnicas; dejá solo el lenguaje del negocio. |
| Asociaciones sin nombre. | Si no podés ponerle un verbo, revisá si la relación existe de verdad. |
| Conceptos de interfaz (Pantalla de alta). | Esos son artefactos del software, no del dominio. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `conceptual` (ver [especificaciones](../guias/especificaciones-json.md#conceptual)) y ejecutá:

```bash
python -m sdkit render mi-modelo-conceptual.json -o salida/
```

---
[← Diagrama de clases](04-clases.md) · [Índice](../README.md#diagramas) · [Diagrama entidad-relación (DER) →](06-der.md)
