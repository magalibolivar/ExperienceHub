# Diagrama de entrada, comportamiento y salida

> Ficha 08 de 12 · Tipo para los scripts: `ibo` · Ejemplo: [`examples/specs/08-entrada-comportamiento-salida.json`](../examples/specs/08-entrada-comportamiento-salida.json)

## 1. Objetivo y propósito
Resumir un proceso como caja negra: qué recibe, qué hace y qué produce. Es la vista más simple de un proceso y sirve de índice para el resto de sus diagramas.

## 2. Cuándo utilizarlo
- Al presentar un proceso de negocio por primera vez.
- Para acordar el alcance de un proceso antes de detallarlo.
- Para verificar que cada salida tenga un paso que la produce y cada entrada se use.

**Cuándo no:**
- Para mostrar el orden de los pasos o las decisiones (usá actividad).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Descripción del proceso, documentos que recibe y emite, disparadores y resultados esperados. |
| Código fuente | Parámetros de entrada y resultados de los servicios principales del proceso. |
| Base de datos | Tablas que el proceso lee (entradas) y escribe (salidas). |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de entrada, comportamiento y salida claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Descripción del proceso, documentos que recibe y emite, disparadores y resultados esperados.
- Código fuente: Parámetros de entrada y resultados de los servicios principales del proceso.
- Base de datos: Tablas que el proceso lee (entradas) y escribe (salidas).

## Qué tenés que dibujar
- Tres columnas: Entradas, Comportamiento y Salidas, con flechas gruesas de izquierda a derecha entre columnas.
- Entradas: datos, documentos, eventos o reglas que el proceso necesita.
- Comportamiento: las transformaciones principales, con verbo en infinitivo (4 a 8 como máximo).
- Salidas: resultados, documentos, cambios de estado o notificaciones.

## Reglas de notación
- Cada salida se puede explicar con al menos un comportamiento.
- Cada entrada es usada por al menos un comportamiento.
- El comportamiento no detalla decisiones ni el orden fino: eso va en la actividad.

## Criterios de diseño de este diagrama
- Columnas del mismo ancho; la del centro con fondo levemente distinto.
- Entradas como hojas blancas, comportamientos como cajas redondeadas y salidas como hojas en el color de las notas.
- Texto breve: una idea por caja.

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
- [ ] Las tres columnas tienen al menos un elemento.
- [ ] Cada salida se justifica por algún comportamiento y cada entrada se usa.
- [ ] Los comportamientos coinciden con las acciones principales del diagrama de actividad.
- [ ] No hay detalle técnico (tablas, clases) salvo que el público sea técnico.
````

## 5. Reglas de modelado y notación
- Cada salida se puede explicar con al menos un comportamiento.
- Cada entrada es usada por al menos un comportamiento.
- El comportamiento no detalla decisiones ni el orden fino: eso va en la actividad.

## 6. Criterios de diseño visual
- Columnas del mismo ancho; la del centro con fondo levemente distinto.
- Entradas como hojas blancas, comportamientos como cajas redondeadas y salidas como hojas en el color de las notas.
- Texto breve: una idea por caja.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Proceso de préstamo: recibe el pedido del socio, sus datos, la disponibilidad de ejemplares y la política de plazos; verifica al socio, asigna ejemplar, calcula la fecha límite y registra; produce el préstamo, el comprobante y el ejemplar marcado como prestado.

**Resultado esperado:** Cuatro entradas, cuatro comportamientos y tres salidas en tres columnas unidas por flechas.

![Diagrama de entrada, comportamiento y salida de ejemplo](../examples/output/08-entrada-comportamiento-salida.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/08-entrada-comportamiento-salida.json`](../examples/specs/08-entrada-comportamiento-salida.json); el SVG editable, en [`examples/output/08-entrada-comportamiento-salida.svg`](../examples/output/08-entrada-comportamiento-salida.svg).

## 8. Checklist de validación
- [ ] Las tres columnas tienen al menos un elemento.
- [ ] Cada salida se justifica por algún comportamiento y cada entrada se usa.
- [ ] Los comportamientos coinciden con las acciones principales del diagrama de actividad.
- [ ] No hay detalle técnico (tablas, clases) salvo que el público sea técnico.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Listar pasos detallados en el comportamiento. | Agrupalos en transformaciones de alto nivel. |
| Confundir salidas con pasos («Guardar en la base»). | La salida es el resultado («Préstamo registrado»), no la acción. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `ibo` (ver [especificaciones](../guias/especificaciones-json.md#ibo)) y ejecutá:

```bash
python -m sdkit render mi-entrada-comportamiento-salida.json -o salida/
```

---
[← Diagrama de roles y responsabilidades](07-roles.md) · [Índice](../README.md#diagramas) · [Diagrama de estados (máquina de estados) →](09-estados.md)
