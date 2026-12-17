# Diagrama de estados (máquina de estados)

> Ficha 09 de 12 · Tipo para los scripts: `state` · Ejemplo: [`examples/specs/09-estados.json`](../examples/specs/09-estados.json)

## 1. Objetivo y propósito
Mostrar los estados por los que pasa una entidad durante su vida y qué eventos la hacen cambiar de uno a otro, con sus condiciones y acciones.

## 2. Cuándo utilizarlo
- Para entidades con ciclo de vida: pedidos, reservas, tickets, cuentas, documentos, planes.
- Para validar reglas del tipo «solo se puede X si está en estado Y».
- Para diseñar los valores de un campo de estado y sus transiciones válidas.

**Cuándo no:**
- Para describir un proceso con varios participantes (usá actividad).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Reglas de negocio sobre el ciclo de vida, eventos que lo modifican y condiciones. |
| Código fuente | Enumeraciones de estado, métodos que cambian el estado y sus validaciones previas. |
| Base de datos | Columna de estado, sus valores posibles (check o tabla de dominio) y triggers que la modifican. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de estados (máquina de estados) claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Reglas de negocio sobre el ciclo de vida, eventos que lo modifican y condiciones.
- Código fuente: Enumeraciones de estado, métodos que cambian el estado y sus validaciones previas.
- Base de datos: Columna de estado, sus valores posibles (check o tabla de dominio) y triggers que la modifican.

## Qué tenés que dibujar
- Un pseudoestado inicial (círculo lleno) y uno o más finales (círculo con borde), si la entidad termina su ciclo.
- Cada estado como una caja muy redondeada con nombre en adjetivo o participio (Pendiente, Aprobado, Cancelado).
- Acciones internas cuando aportan: «entry / …», «do / …», «exit / …».
- Transiciones con flecha llena y la etiqueta «evento [condición] / acción».
- Pseudoestados de decisión (rombo chico) cuando un mismo evento lleva a estados distintos según una condición.

## Reglas de notación
- Desde cada estado, los eventos con la misma condición no pueden llevar a dos estados distintos.
- Todo estado es alcanzable desde el inicial y tiene al menos una salida, salvo los finales.
- Los nombres de los estados coinciden con los valores reales del campo de estado.
- Las condiciones van entre corchetes y las acciones después de la barra.

## Criterios de diseño de este diagrama
- Flujo principal de arriba hacia abajo (o de izquierda a derecha) y los caminos de excepción hacia los costados.
- Etiquetas de transición cerca de la mitad de la flecha, sin cruzar estados.
- Un diagrama por entidad.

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
- [ ] Hay un estado inicial y todos los estados son alcanzables.
- [ ] Ningún estado (salvo los finales) queda sin transición de salida.
- [ ] Las transiciones tienen evento y, cuando corresponde, condición.
- [ ] Los estados coinciden con los valores del campo de estado en el código o en la base.
- [ ] Las reglas de negocio sobre el ciclo de vida se pueden leer en el diagrama.
````

## 5. Reglas de modelado y notación
- Desde cada estado, los eventos con la misma condición no pueden llevar a dos estados distintos.
- Todo estado es alcanzable desde el inicial y tiene al menos una salida, salvo los finales.
- Los nombres de los estados coinciden con los valores reales del campo de estado.
- Las condiciones van entre corchetes y las acciones después de la barra.

## 6. Criterios de diseño visual
- Flujo principal de arriba hacia abajo (o de izquierda a derecha) y los caminos de excepción hacia los costados.
- Etiquetas de transición cerca de la mitad de la flecha, sin cruzar estados.
- Un diagrama por entidad.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Ejemplar de biblioteca: nace Disponible; puede reservarse o prestarse; una reserva vence o se retira dentro de 48 h; al devolverse vuelve a Disponible si está bien o pasa a En reparación si está dañado; desde reparación vuelve a Disponible o se da de baja.

**Resultado esperado:** Cinco estados, un inicial y un final, y diez transiciones etiquetadas con evento y condición.

![Diagrama de estados (máquina de estados) de ejemplo](../examples/output/09-estados.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/09-estados.json`](../examples/specs/09-estados.json); el SVG editable, en [`examples/output/09-estados.svg`](../examples/output/09-estados.svg).

## 8. Checklist de validación
- [ ] Hay un estado inicial y todos los estados son alcanzables.
- [ ] Ningún estado (salvo los finales) queda sin transición de salida.
- [ ] Las transiciones tienen evento y, cuando corresponde, condición.
- [ ] Los estados coinciden con los valores del campo de estado en el código o en la base.
- [ ] Las reglas de negocio sobre el ciclo de vida se pueden leer en el diagrama.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Usar verbos como estados («Aprobar»). | Los estados son situaciones: «Aprobado». |
| Transiciones sin evento. | Escribí qué la dispara (acción del usuario, tiempo, sistema). |
| Estados que no existen en el sistema. | Contrastá con la enumeración o la columna de estado. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `state` (ver [especificaciones](../guias/especificaciones-json.md#state)) y ejecutá:

```bash
python -m sdkit render mi-estados.json -o salida/
```

---
[← Diagrama de entrada, comportamiento y salida](08-entrada-comportamiento-salida.md) · [Índice](../README.md#diagramas) · [Diagrama de componentes →](10-componentes.md)
