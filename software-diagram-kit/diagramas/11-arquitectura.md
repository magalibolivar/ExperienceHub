# Diagrama de arquitectura de software

> Ficha 11 de 12 · Tipo para los scripts: `architecture` · Ejemplo: [`examples/specs/11-arquitectura.json`](../examples/specs/11-arquitectura.json)

## 1. Objetivo y propósito
Dar una vista de alto nivel de cómo está organizado el sistema: capas o contenedores, sus responsabilidades, cómo se comunican y con qué actores y sistemas externos interactúa.

## 2. Cuándo utilizarlo
- Al empezar un proyecto, para acordar el estilo arquitectónico (capas, hexagonal, microservicios, cliente-servidor…).
- Para presentar el sistema a alguien nuevo en una sola imagen.
- Como primera figura de la documentación técnica.

**Cuándo no:**
- Para el detalle de dependencias entre módulos (usá componentes) o de servidores (usá despliegue).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Estilo arquitectónico, requisitos no funcionales, tecnologías, actores e integraciones. |
| Código fuente | Estructura de proyectos y carpetas, puntos de entrada, capas y referencias entre ellas. |
| Base de datos | Motores, bases y su uso por cada capa o servicio. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de arquitectura de software claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Estilo arquitectónico, requisitos no funcionales, tecnologías, actores e integraciones.
- Código fuente: Estructura de proyectos y carpetas, puntos de entrada, capas y referencias entre ellas.
- Base de datos: Motores, bases y su uso por cada capa o servicio.

## Qué tenés que dibujar
- Los actores o sistemas externos que usan el sistema, arriba o a la izquierda.
- Cada capa o contenedor como un marco con nombre y sus elementos adentro (cajas con nombre y una línea de responsabilidad).
- Almacenes de datos como cilindros.
- Flechas de comunicación con el protocolo o el tipo de llamada cuando importa (HTTP, SQL, mensajes).

## Reglas de notación
- La dirección de las flechas respeta las reglas del estilo elegido (en capas, cada capa solo usa la de abajo).
- Cada elemento tiene una responsabilidad única y clara.
- Las tecnologías se indican en un subtítulo, no en el nombre.

## Criterios de diseño de este diagrama
- Capas apiladas de arriba (presentación) hacia abajo (datos), o contenedores de izquierda a derecha.
- Pocas palabras por caja; la tecnología en texto chico debajo.
- Leyenda si se usan colores o formas con significado.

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
- [ ] Están todos los actores y sistemas externos.
- [ ] Ninguna flecha viola las reglas del estilo arquitectónico (o la excepción está explicada).
- [ ] Los nombres de capas y elementos coinciden con los proyectos o carpetas reales.
- [ ] Se entiende sin conocer el código.
````

## 5. Reglas de modelado y notación
- La dirección de las flechas respeta las reglas del estilo elegido (en capas, cada capa solo usa la de abajo).
- Cada elemento tiene una responsabilidad única y clara.
- Las tecnologías se indican en un subtítulo, no en el nombre.

## 6. Criterios de diseño visual
- Capas apiladas de arriba (presentación) hacia abajo (datos), o contenedores de izquierda a derecha.
- Pocas palabras por caja; la tecnología en texto chico debajo.
- Leyenda si se usan colores o formas con significado.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Sistema de biblioteca en cuatro capas: Presentación (aplicación web), Aplicación (servicios de aplicación y seguridad), Dominio (modelo de dominio) y Datos (repositorios y base de datos), usado por el bibliotecario.

**Resultado esperado:** Un actor arriba, cuatro marcos apilados con sus elementos y flechas que bajan de capa en capa con HTTP y SQL como etiquetas.

![Diagrama de arquitectura de software de ejemplo](../examples/output/11-arquitectura.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/11-arquitectura.json`](../examples/specs/11-arquitectura.json); el SVG editable, en [`examples/output/11-arquitectura.svg`](../examples/output/11-arquitectura.svg).

## 8. Checklist de validación
- [ ] Están todos los actores y sistemas externos.
- [ ] Ninguna flecha viola las reglas del estilo arquitectónico (o la excepción está explicada).
- [ ] Los nombres de capas y elementos coinciden con los proyectos o carpetas reales.
- [ ] Se entiende sin conocer el código.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Llenar la arquitectura de clases. | Quedate en capas, contenedores o servicios. |
| Flechas en ambos sentidos entre capas. | Si la capa de abajo necesita avisar, documentá el mecanismo (eventos, interfaces). |
| Nombres de tecnología como única descripción. | Decí qué hace cada elemento y poné la tecnología como dato secundario. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `architecture` (ver [especificaciones](../guias/especificaciones-json.md#architecture)) y ejecutá:

```bash
python -m sdkit render mi-arquitectura.json -o salida/
```

---
[← Diagrama de componentes](10-componentes.md) · [Índice](../README.md#diagramas) · [Diagrama de despliegue →](12-despliegue.md)
