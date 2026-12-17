# Diagrama de secuencia

> Ficha 03 de 12 · Tipo para los scripts: `sequence` · Ejemplo: [`examples/specs/03-secuencia.json`](../examples/specs/03-secuencia.json)

## 1. Objetivo y propósito
Mostrar cómo colaboran los objetos o componentes para resolver un caso de uso, en orden temporal: quién llama a quién, con qué mensaje y qué devuelve. Es el puente entre el análisis (casos de uso) y el código.

## 2. Cuándo utilizarlo
- Para diseñar o documentar la realización de cada caso de uso.
- Para explicar cómo atraviesa la petición las capas de la arquitectura.
- Para revisar que el diseño respete las responsabilidades de cada capa.
- En sistemas implementados, para documentar el comportamiento real a partir del código.

**Cuándo no:**
- Para mostrar reglas de negocio complejas con muchas ramas (usá actividad).
- Para mostrar la estructura estática (usá clases).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Flujo del caso de uso y, si existe, la arquitectura en capas prevista. |
| Código fuente | La cadena real de llamadas: punto de entrada (pantalla, controlador, endpoint) → servicios → repositorios → base o servicios externos. |
| Base de datos | Las operaciones de persistencia (consultas, procedimientos) que cierra la secuencia. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de secuencia claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Flujo del caso de uso y, si existe, la arquitectura en capas prevista.
- Código fuente: La cadena real de llamadas: punto de entrada (pantalla, controlador, endpoint) → servicios → repositorios → base o servicios externos.
- Base de datos: Las operaciones de persistencia (consultas, procedimientos) que cierra la secuencia.

## Qué tenés que dibujar
- Participantes arriba, de izquierda a derecha en el orden en que intervienen: actor, interfaz, lógica, acceso a datos, base de datos o sistema externo.
- Líneas de vida punteadas debajo de cada participante.
- Mensajes síncronos con línea continua y punta llena; retornos con línea punteada y punta abierta.
- Mensajes numerados en orden, con el nombre real del método y sus parámetros principales.
- Fragmentos «alt», «opt» y «loop» con su condición entre corchetes para los caminos alternativos y las repeticiones.
- Notas para aclarar reglas que no se ven en los mensajes.

## Reglas de notación
- El nombre de cada mensaje es una operación del participante que lo recibe.
- Si el sistema ya existe, los nombres de clases y métodos son los del código, con la misma ortografía.
- Las llamadas respetan la arquitectura: la interfaz no habla directo con la base si hay una capa de datos.
- Cada «alt» tiene una sección por condición y las condiciones son excluyentes.
- Los mensajes a sí mismo (self-call) se usan para pasos internos relevantes, no para cada línea de código.

## Criterios de diseño de este diagrama
- Cabeceras de participantes con el mismo alto; los actores con muñequito y la base con cilindro.
- Texto de los mensajes sobre la flecha, partido en dos líneas si supera unos 40 caracteres.
- Fragmentos con pestaña gris y borde punteado; no deben tapar mensajes.
- Si pasa de ~25 mensajes, separá en un diagrama principal y referencias («ref»).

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
- [ ] Cada mensaje llega a un participante que tiene esa operación (en el código o en el diagrama de clases).
- [ ] Toda llamada que devuelve un valor tiene su retorno punteado.
- [ ] Los fragmentos tienen su condición y cubren los flujos alternativos del caso de uso.
- [ ] El orden de los participantes refleja las capas (de la interfaz a los datos).
- [ ] Los nombres coinciden exactamente con el código (si existe) y con el diagrama de clases.
- [ ] La numeración es correlativa y no hay mensajes cortados ni superpuestos.
````

## 5. Reglas de modelado y notación
- El nombre de cada mensaje es una operación del participante que lo recibe.
- Si el sistema ya existe, los nombres de clases y métodos son los del código, con la misma ortografía.
- Las llamadas respetan la arquitectura: la interfaz no habla directo con la base si hay una capa de datos.
- Cada «alt» tiene una sección por condición y las condiciones son excluyentes.
- Los mensajes a sí mismo (self-call) se usan para pasos internos relevantes, no para cada línea de código.

## 6. Criterios de diseño visual
- Cabeceras de participantes con el mismo alto; los actores con muñequito y la base con cilindro.
- Texto de los mensajes sobre la flecha, partido en dos líneas si supera unos 40 caracteres.
- Fragmentos con pestaña gris y borde punteado; no deben tapar mensajes.
- Si pasa de ~25 mensajes, separá en un diagrama principal y referencias («ref»).

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Caso de uso «Registrar préstamo» en una arquitectura en capas: PantallaPrestamo (interfaz), ServicioPrestamos (lógica), RepositorioPrestamos (datos) y la base. El servicio valida al socio; si está habilitado y hay ejemplar, guarda el préstamo y devuelve el comprobante; si no, devuelve un error con el motivo.

**Resultado esperado:** Cinco participantes, diez mensajes numerados, un auto-mensaje validarSocioHabilitado, un fragmento «alt» con dos secciones (préstamo posible / no se puede prestar) y una nota sobre el cálculo de la fecha de devolución.

![Diagrama de secuencia de ejemplo](../examples/output/03-secuencia.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/03-secuencia.json`](../examples/specs/03-secuencia.json); el SVG editable, en [`examples/output/03-secuencia.svg`](../examples/output/03-secuencia.svg).

## 8. Checklist de validación
- [ ] Cada mensaje llega a un participante que tiene esa operación (en el código o en el diagrama de clases).
- [ ] Toda llamada que devuelve un valor tiene su retorno punteado.
- [ ] Los fragmentos tienen su condición y cubren los flujos alternativos del caso de uso.
- [ ] El orden de los participantes refleja las capas (de la interfaz a los datos).
- [ ] Los nombres coinciden exactamente con el código (si existe) y con el diagrama de clases.
- [ ] La numeración es correlativa y no hay mensajes cortados ni superpuestos.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Inventar métodos que no existen. | Si el sistema está implementado, tomá los nombres del código y verificalos con la herramienta de verificación. |
| Saltar capas (interfaz → base de datos). | Respetá la arquitectura o documentá la excepción con una nota. |
| Mensajes en lenguaje natural largo («el sistema busca al socio y verifica…»). | Usá la operación (buscarSocio(id)) y llevá la explicación a una nota. |
| Un «alt» sin condiciones. | Escribí cada condición entre corchetes. |
| Diagramas ilegibles por la cantidad de mensajes. | Extraé subsecuencias con «ref» y documentalas aparte. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `sequence` (ver [especificaciones](../guias/especificaciones-json.md#sequence)) y ejecutá:

```bash
python -m sdkit render mi-secuencia.json -o salida/
```

---
[← Diagrama de actividad](02-actividad.md) · [Índice](../README.md#diagramas) · [Diagrama de clases →](04-clases.md)
