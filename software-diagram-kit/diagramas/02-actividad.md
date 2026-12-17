# Diagrama de actividad

> Ficha 02 de 12 · Tipo para los scripts: `activity` · Ejemplo: [`examples/specs/02-actividad.json`](../examples/specs/02-actividad.json)

## 1. Objetivo y propósito
Describir el flujo de un proceso de negocio o de un caso de uso: qué pasos se hacen, en qué orden, quién los hace y qué decisiones cambian el camino. Con carriles (swimlanes) deja claro el responsable de cada paso.

## 2. Cuándo utilizarlo
- Para modelar un proceso de negocio de punta a punta, con sus roles.
- Para explicar el flujo principal y los alternativos de un caso de uso.
- Para revisar reglas de negocio: cada rombo es una regla que hay que poder justificar.
- Para describir procesos técnicos (instalación, login, backup) donde hay decisiones.

**Cuándo no:**
- Para mostrar qué objetos se llaman entre sí (usá secuencia).
- Para mostrar los estados por los que pasa una sola entidad (usá estados).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Descripción del proceso, flujo normal y alternativos del caso de uso, reglas de negocio, roles que intervienen. |
| Código fuente | Métodos de servicio o controladores del caso de uso: cada validación con if es candidata a decisión. |
| Base de datos | No suele ser necesaria; los estados guardados pueden confirmar los finales posibles. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de actividad claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Descripción del proceso, flujo normal y alternativos del caso de uso, reglas de negocio, roles que intervienen.
- Código fuente: Métodos de servicio o controladores del caso de uso: cada validación con if es candidata a decisión.
- Base de datos: No suele ser necesaria; los estados guardados pueden confirmar los finales posibles.

## Qué tenés que dibujar
- Un carril vertical por rol o sistema que participa, con el nombre en el encabezado.
- Un nodo inicial (círculo lleno) y uno o más nodos finales (círculo con borde).
- Acciones como rectángulos redondeados, con verbo en infinitivo y, si hace falta, un subtítulo corto.
- Decisiones como rombos con una pregunta; cada salida lleva su condición («Sí» / «No» o la condición concreta).
- Flechas de flujo ortogonales (solo tramos horizontales y verticales) que no atraviesan otras acciones.
- Notas para reglas de negocio importantes, ligadas a la acción que las aplica.

## Reglas de notación
- Toda acción tiene una sola flecha de entrada y una de salida; las bifurcaciones se hacen con rombos.
- Las condiciones de salida de un rombo son excluyentes y cubren todos los casos.
- Cada acción va en el carril de quien la ejecuta: si la hace el sistema, va en el carril del sistema.
- Los flujos paralelos (si existen) se modelan con barras de fork/join.
- Todos los caminos terminan en un nodo final; no quedan acciones sin salida.

## Criterios de diseño de este diagrama
- Carriles del mismo ancho, con fondo alternado muy suave para distinguirlos.
- El flujo principal baja en línea recta; los alternativos salen por los costados de los rombos.
- Las etiquetas de condición van pegadas a la salida del rombo, nunca en el medio de la flecha.
- Si el proceso no entra en una pantalla, partilo en subprocesos y usá un diagrama por subproceso.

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
- [ ] Hay un único nodo inicial y todos los caminos llegan a un nodo final.
- [ ] Cada rombo tiene una pregunta y todas sus salidas tienen condición.
- [ ] Cada acción está en el carril del rol que la ejecuta.
- [ ] Ninguna flecha atraviesa una acción ni tapa un texto.
- [ ] Los pasos coinciden con el flujo del caso de uso y con las reglas de negocio documentadas.
- [ ] Los nombres de los roles coinciden con el diagrama de casos de uso y con roles y responsabilidades.
````

## 5. Reglas de modelado y notación
- Toda acción tiene una sola flecha de entrada y una de salida; las bifurcaciones se hacen con rombos.
- Las condiciones de salida de un rombo son excluyentes y cubren todos los casos.
- Cada acción va en el carril de quien la ejecuta: si la hace el sistema, va en el carril del sistema.
- Los flujos paralelos (si existen) se modelan con barras de fork/join.
- Todos los caminos terminan en un nodo final; no quedan acciones sin salida.

## 6. Criterios de diseño visual
- Carriles del mismo ancho, con fondo alternado muy suave para distinguirlos.
- El flujo principal baja en línea recta; los alternativos salen por los costados de los rombos.
- Las etiquetas de condición van pegadas a la salida del rombo, nunca en el medio de la flecha.
- Si el proceso no entra en una pantalla, partilo en subprocesos y usá un diagrama por subproceso.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Proceso «Registrar préstamo». El socio pide un libro en el mostrador; el bibliotecario lo identifica; el sistema verifica si está habilitado (si no, se informa el motivo y termina). Si no hay ejemplar disponible, el socio puede dejar una reserva. Si hay, el sistema registra el préstamo y calcula la fecha de devolución, y el bibliotecario entrega el libro con el comprobante.

**Resultado esperado:** Tres carriles (Socio, Bibliotecario, Sistema), dos rombos encadenados en el carril del sistema, tres finales distintos (rechazo, reserva y préstamo entregado) y el flujo principal bajando por el centro.

![Diagrama de actividad de ejemplo](../examples/output/02-actividad.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/02-actividad.json`](../examples/specs/02-actividad.json); el SVG editable, en [`examples/output/02-actividad.svg`](../examples/output/02-actividad.svg).

## 8. Checklist de validación
- [ ] Hay un único nodo inicial y todos los caminos llegan a un nodo final.
- [ ] Cada rombo tiene una pregunta y todas sus salidas tienen condición.
- [ ] Cada acción está en el carril del rol que la ejecuta.
- [ ] Ninguna flecha atraviesa una acción ni tapa un texto.
- [ ] Los pasos coinciden con el flujo del caso de uso y con las reglas de negocio documentadas.
- [ ] Los nombres de los roles coinciden con el diagrama de casos de uso y con roles y responsabilidades.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Rombos sin condición en las salidas. | Escribí la condición en cada salida; si son más de dos caminos, nombralos todos. |
| Acciones del sistema en el carril del usuario. | Preguntá quién ejecuta el paso, no quién lo ve. |
| Flechas que cruzan acciones. | Reordená las filas o sacá la rama por el costado del rombo. |
| Un solo diagrama gigante. | Dividí por subproceso y enlazalos con una acción «Ejecutar subproceso X». |
| Confundir actividad con estados. | Actividad describe trabajo (verbos); estados describe situaciones de una entidad (adjetivos o participios). |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `activity` (ver [especificaciones](../guias/especificaciones-json.md#activity)) y ejecutá:

```bash
python -m sdkit render mi-actividad.json -o salida/
```

---
[← Diagrama de casos de uso](01-casos-de-uso.md) · [Índice](../README.md#diagramas) · [Diagrama de secuencia →](03-secuencia.md)
