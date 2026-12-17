# Diagrama de roles y responsabilidades

> Ficha 07 de 12 · Tipo para los scripts: `roles` · Ejemplo: [`examples/specs/07-roles.json`](../examples/specs/07-roles.json)

## 1. Objetivo y propósito
Mostrar los roles que participan en un proceso o sistema, qué responsabilidad tiene cada uno y qué se entregan entre sí. Es una vista organizacional, previa o complementaria a los casos de uso.

## 2. Cuándo utilizarlo
- Al relevar un proceso de negocio, antes de modelar casos de uso.
- Para documentar la matriz de responsabilidades de un sistema con varios perfiles.
- Para explicar quién depende de quién en un circuito (traspasos, aprobaciones).

**Cuándo no:**
- Para detallar permisos técnicos pantalla por pantalla (usá una matriz de roles y accesos en tabla).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Organigrama del proceso, descripción de cada rol, circuitos de aprobación, matriz RACI si existe. |
| Código fuente | Roles o perfiles definidos en el sistema de permisos, y qué funciones habilita cada uno. |
| Base de datos | Tablas de roles, perfiles y permisos. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de roles y responsabilidades claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Organigrama del proceso, descripción de cada rol, circuitos de aprobación, matriz RACI si existe.
- Código fuente: Roles o perfiles definidos en el sistema de permisos, y qué funciones habilita cada uno.
- Base de datos: Tablas de roles, perfiles y permisos.

## Qué tenés que dibujar
- Cada rol como un muñequito con su nombre y una frase corta con su responsabilidad principal.
- Flechas entre roles con lo que uno le entrega o le pide al otro («entrega el comprobante», «aprueba el plan»).
- Opcionalmente, jerarquías de roles (un rol específico que hereda de uno general) con triángulo hueco.

## Reglas de notación
- Un rol describe una función, no una persona ni un puesto con nombre propio.
- Cada flecha tiene un verbo y un objeto; si la interacción es en los dos sentidos, dibujá dos flechas.
- Los roles coinciden con los actores de los casos de uso y los carriles de la actividad.

## Criterios de diseño de este diagrama
- Roles distribuidos en línea o en triángulo, con espacio suficiente para las etiquetas.
- Etiquetas de las flechas en cursiva, en un recuadro blanco para que no se mezclen con las líneas.
- No más de 6–8 roles por diagrama.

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
- [ ] Cada rol tiene nombre y responsabilidad.
- [ ] Cada flecha tiene un verbo y se entiende sin leer otro documento.
- [ ] Los roles coinciden con los actores, los carriles y la matriz de accesos.
- [ ] No hay roles sin ninguna interacción (o están justificados).
````

## 5. Reglas de modelado y notación
- Un rol describe una función, no una persona ni un puesto con nombre propio.
- Cada flecha tiene un verbo y un objeto; si la interacción es en los dos sentidos, dibujá dos flechas.
- Los roles coinciden con los actores de los casos de uso y los carriles de la actividad.

## 6. Criterios de diseño visual
- Roles distribuidos en línea o en triángulo, con espacio suficiente para las etiquetas.
- Etiquetas de las flechas en cursiva, en un recuadro blanco para que no se mezclen con las líneas.
- No más de 6–8 roles por diagrama.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Biblioteca: el Socio pide y devuelve libros; el Bibliotecario registra préstamos y entrega comprobantes; el Jefe de biblioteca fija plazos y montos de multa y recibe informes de atrasos.

**Resultado esperado:** Tres roles en línea con su responsabilidad debajo y cuatro flechas etiquetadas que muestran los intercambios en ambos sentidos.

![Diagrama de roles y responsabilidades de ejemplo](../examples/output/07-roles.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/07-roles.json`](../examples/specs/07-roles.json); el SVG editable, en [`examples/output/07-roles.svg`](../examples/output/07-roles.svg).

## 8. Checklist de validación
- [ ] Cada rol tiene nombre y responsabilidad.
- [ ] Cada flecha tiene un verbo y se entiende sin leer otro documento.
- [ ] Los roles coinciden con los actores, los carriles y la matriz de accesos.
- [ ] No hay roles sin ninguna interacción (o están justificados).

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Usar nombres de personas o áreas. | Usá el rol funcional («Aprobador», «Cajero»). |
| Flechas sin texto. | Escribí qué se entrega o se pide; si no se puede, revisá si la relación existe. |
| Mezclar sistemas con personas sin distinguirlos. | Si un sistema externo participa, marcalo con «sistema» o dejalo para el diagrama de casos de uso. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `roles` (ver [especificaciones](../guias/especificaciones-json.md#roles)) y ejecutá:

```bash
python -m sdkit render mi-roles.json -o salida/
```

---
[← Diagrama entidad-relación (DER)](06-der.md) · [Índice](../README.md#diagramas) · [Diagrama de entrada, comportamiento y salida →](08-entrada-comportamiento-salida.md)
