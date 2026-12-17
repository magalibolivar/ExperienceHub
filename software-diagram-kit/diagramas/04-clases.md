# Diagrama de clases

> Ficha 04 de 12 · Tipo para los scripts: `class` · Ejemplo: [`examples/specs/04-clases.json`](../examples/specs/04-clases.json)

## 1. Objetivo y propósito
Describir la estructura estática del software: clases, interfaces y enumeraciones con sus atributos, operaciones y relaciones. Sirve tanto para diseñar como para documentar un sistema existente.

## 2. Cuándo utilizarlo
- Para el diseño del dominio y de las capas de la solución.
- Para documentar las clases que participan en un caso de uso (derivadas de su secuencia).
- Para explicar patrones de diseño (herencia, interfaces, composición).
- Para relevar un sistema existente a partir de su código.

**Cuándo no:**
- En el análisis inicial con usuarios de negocio (usá el modelo conceptual).
- Para mostrar la base de datos (usá el DER).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Modelo conceptual, glosario y responsabilidades de cada capa o componente. |
| Código fuente | Declaraciones de clases, interfaces y enums; atributos y propiedades; firmas de métodos públicos; herencia e implementación; referencias entre clases. |
| Base de datos | Opcional: ayuda a confirmar atributos de las entidades persistentes. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de clases claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Modelo conceptual, glosario y responsabilidades de cada capa o componente.
- Código fuente: Declaraciones de clases, interfaces y enums; atributos y propiedades; firmas de métodos públicos; herencia e implementación; referencias entre clases.
- Base de datos: Opcional: ayuda a confirmar atributos de las entidades persistentes.

## Qué tenés que dibujar
- Cada clase como una caja de tres compartimientos: nombre, atributos y operaciones.
- Interfaces con el estereotipo «interface»; clases abstractas con el nombre en cursiva; enumeraciones con «enumeration» y sus valores.
- Visibilidad (+ público, - privado, # protegido) y tipos: «- fecha: Date», «+ calcularTotal(): Money».
- Relaciones: asociación (línea), agregación (rombo hueco), composición (rombo lleno), herencia (triángulo hueco), realización (punteada con triángulo hueco) y dependencia (punteada con flecha abierta).
- Multiplicidades en los dos extremos de las asociaciones (1, 0..1, 0..*, 1..*).
- Paquetes o capas como marcos con nombre, cuando el diagrama mezcla capas.

## Reglas de notación
- La herencia apunta de la clase hija a la padre; la realización, de la clase a la interfaz.
- Composición solo si la parte no existe sin el todo; si no, agregación o asociación.
- Las multiplicidades se leen desde la clase opuesta: «un Socio tiene 0..* Préstamos».
- Si el sistema existe, los nombres, tipos y firmas son los del código.
- No se repiten como atributos las asociaciones que ya están dibujadas (o se aclara la convención elegida).

## Criterios de diseño de este diagrama
- Encabezado de la clase con color suave y el nombre en negrita centrado.
- Las jerarquías de herencia se dibujan con el padre arriba.
- Agrupá por capa o paquete con marcos de borde fino y título en mayúsculas.
- Si una clase tiene muchos miembros, mostrá los relevantes al diagrama y dejá «…» como indicador.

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
- [ ] Cada clase, atributo y método existe en el código (si está implementado) con el mismo nombre.
- [ ] Las flechas de herencia y realización apuntan al padre o a la interfaz.
- [ ] Todas las asociaciones tienen multiplicidad en ambos extremos.
- [ ] Los rombos de agregación y composición están del lado del todo.
- [ ] Las clases usadas en las secuencias aparecen con las operaciones que se les invocan.
- [ ] No hay clases aisladas sin justificación.
````

## 5. Reglas de modelado y notación
- La herencia apunta de la clase hija a la padre; la realización, de la clase a la interfaz.
- Composición solo si la parte no existe sin el todo; si no, agregación o asociación.
- Las multiplicidades se leen desde la clase opuesta: «un Socio tiene 0..* Préstamos».
- Si el sistema existe, los nombres, tipos y firmas son los del código.
- No se repiten como atributos las asociaciones que ya están dibujadas (o se aclara la convención elegida).

## 6. Criterios de diseño visual
- Encabezado de la clase con color suave y el nombre en negrita centrado.
- Las jerarquías de herencia se dibujan con el padre arriba.
- Agrupá por capa o paquete con marcos de borde fino y título en mayúsculas.
- Si una clase tiene muchos miembros, mostrá los relevantes al diagrama y dejá «…» como indicador.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Dominio de préstamos: Persona (abstracta) y su hija Socio; Préstamo con fechas y métodos estaVencido y calcularMulta; Libro compuesto por Ejemplares; un ServicioPrestamos que depende de la interfaz IRepositorioPrestamos.

**Resultado esperado:** Dos paquetes (Dominio y Servicios), una herencia Socio → Persona, una composición Libro ◆— Ejemplar 1..*, asociaciones Socio 1 — 0..* Préstamo y Préstamo 0..* — 1 Ejemplar, y dependencias punteadas desde el servicio.

![Diagrama de clases de ejemplo](../examples/output/04-clases.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/04-clases.json`](../examples/specs/04-clases.json); el SVG editable, en [`examples/output/04-clases.svg`](../examples/output/04-clases.svg).

## 8. Checklist de validación
- [ ] Cada clase, atributo y método existe en el código (si está implementado) con el mismo nombre.
- [ ] Las flechas de herencia y realización apuntan al padre o a la interfaz.
- [ ] Todas las asociaciones tienen multiplicidad en ambos extremos.
- [ ] Los rombos de agregación y composición están del lado del todo.
- [ ] Las clases usadas en las secuencias aparecen con las operaciones que se les invocan.
- [ ] No hay clases aisladas sin justificación.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Mezclar el modelo de base de datos con el de clases (claves foráneas como atributos). | En clases, la relación se dibuja como asociación; las FK van al DER. |
| Composición en todas partes. | Usala solo cuando el ciclo de vida de la parte depende del todo. |
| Diagramas con 60 clases. | Hacé uno por caso de uso o por capa, y un general solo con las clases centrales. |
| Firmas distintas a las del código. | Relevá las firmas del código o verificá con la herramienta de verificación. |
| Flechas de herencia invertidas. | El triángulo siempre toca a la clase más general. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `class` (ver [especificaciones](../guias/especificaciones-json.md#class)) y ejecutá:

```bash
python -m sdkit render mi-clases.json -o salida/
```

---
[← Diagrama de secuencia](03-secuencia.md) · [Índice](../README.md#diagramas) · [Modelo conceptual (modelo de dominio) →](05-modelo-conceptual.md)
