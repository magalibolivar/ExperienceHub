# Diagrama de componentes

> Ficha 10 de 12 · Tipo para los scripts: `component` · Ejemplo: [`examples/specs/10-componentes.json`](../examples/specs/10-componentes.json)

## 1. Objetivo y propósito
Mostrar cómo se divide el software en partes reemplazables (componentes, módulos, servicios, librerías), qué interfaces ofrecen y de qué dependen.

## 2. Cuándo utilizarlo
- Para documentar la modularización de un sistema o de una solución con varios proyectos.
- Para planificar el trabajo en equipos o la migración de un módulo.
- Para mostrar integraciones con sistemas externos.

**Cuándo no:**
- Para mostrar servidores y redes (usá despliegue).
- Para mostrar clases (usá clases).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Arquitectura prevista, módulos funcionales e integraciones. |
| Código fuente | Proyectos, paquetes o módulos; referencias entre ellos (archivos de proyecto, imports, package.json, pom.xml); interfaces públicas; clientes de APIs externas. |
| Base de datos | Qué componentes acceden a qué bases o esquemas. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de componentes claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Arquitectura prevista, módulos funcionales e integraciones.
- Código fuente: Proyectos, paquetes o módulos; referencias entre ellos (archivos de proyecto, imports, package.json, pom.xml); interfaces públicas; clientes de APIs externas.
- Base de datos: Qué componentes acceden a qué bases o esquemas.

## Qué tenés que dibujar
- Componentes como cajas con el estereotipo «component» y el ícono de componente.
- Interfaces provistas como círculos (lollipop) unidas al componente que las implementa.
- Dependencias como flechas punteadas desde el componente que usa hacia el que es usado (o hacia la interfaz requerida).
- Bases de datos como cilindros y sistemas externos con estereotipo «external».
- Agrupaciones (subsistemas, capas o límites) como marcos con nombre.

## Reglas de notación
- Las dependencias apuntan del que usa al usado.
- No hay dependencias circulares sin justificar.
- Cada componente tiene una responsabilidad que se puede resumir en una frase.
- Si el sistema existe, los componentes corresponden a proyectos o paquetes reales.

## Criterios de diseño de este diagrama
- Flujo de izquierda a derecha: consumidores → componentes de negocio → infraestructura.
- Etiquetas en las flechas solo cuando aportan (protocolo, tipo de dato).
- Agrupaciones con borde fino y título en mayúsculas.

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
- [ ] Cada componente tiene nombre y responsabilidad.
- [ ] Las dependencias tienen el sentido correcto y no hay ciclos sin justificar.
- [ ] Los componentes coinciden con los proyectos o paquetes reales (si existen).
- [ ] Las integraciones externas están todas y con su protocolo.
````

## 5. Reglas de modelado y notación
- Las dependencias apuntan del que usa al usado.
- No hay dependencias circulares sin justificar.
- Cada componente tiene una responsabilidad que se puede resumir en una frase.
- Si el sistema existe, los componentes corresponden a proyectos o paquetes reales.

## 6. Criterios de diseño visual
- Flujo de izquierda a derecha: consumidores → componentes de negocio → infraestructura.
- Etiquetas en las flechas solo cuando aportan (protocolo, tipo de dato).
- Agrupaciones con borde fino y título en mayúsculas.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Sistema de biblioteca con una interfaz web, componentes de Préstamos, Catálogo y Notificaciones, una base de datos y un servidor de correo externo; Préstamos ofrece la interfaz IPrestamos que usa la interfaz web.

**Resultado esperado:** Dos marcos (Aplicación e Infraestructura), cinco componentes, una interfaz provista, la base como cilindro y dependencias etiquetadas.

![Diagrama de componentes de ejemplo](../examples/output/10-componentes.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/10-componentes.json`](../examples/specs/10-componentes.json); el SVG editable, en [`examples/output/10-componentes.svg`](../examples/output/10-componentes.svg).

## 8. Checklist de validación
- [ ] Cada componente tiene nombre y responsabilidad.
- [ ] Las dependencias tienen el sentido correcto y no hay ciclos sin justificar.
- [ ] Los componentes coinciden con los proyectos o paquetes reales (si existen).
- [ ] Las integraciones externas están todas y con su protocolo.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Dibujar clases como componentes. | Un componente agrupa varias clases y se puede reemplazar como unidad. |
| Flechas de dependencia al revés. | Preguntá «¿quién necesita a quién para compilar o funcionar?». |
| Omitir sistemas externos. | Todo servicio externo que se llama es parte del diagrama. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `component` (ver [especificaciones](../guias/especificaciones-json.md#component)) y ejecutá:

```bash
python -m sdkit render mi-componentes.json -o salida/
```

---
[← Diagrama de estados (máquina de estados)](09-estados.md) · [Índice](../README.md#diagramas) · [Diagrama de arquitectura de software →](11-arquitectura.md)
