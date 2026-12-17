# Diagrama de despliegue

> Ficha 12 de 12 · Tipo para los scripts: `deployment` · Ejemplo: [`examples/specs/12-despliegue.json`](../examples/specs/12-despliegue.json)

## 1. Objetivo y propósito
Mostrar en qué infraestructura física o virtual corre el sistema: nodos (equipos, servidores, contenedores, servicios en la nube), qué artefactos se instalan en cada uno y cómo se comunican.

## 2. Cuándo utilizarlo
- Para planificar la instalación o la puesta en producción.
- Para documentar requisitos de hardware, red y seguridad.
- Para explicar entornos (desarrollo, pruebas, producción).

**Cuándo no:**
- Para mostrar la lógica interna del software (usá componentes o arquitectura).

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Requisitos de hardware y red, entornos, políticas de seguridad. |
| Código fuente | Archivos de despliegue: instaladores, Dockerfile, docker-compose, manifiestos de Kubernetes, pipelines, cadenas de conexión. |
| Base de datos | Motor, versión, servidor o servicio donde corre y puerto. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de despliegue claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Requisitos de hardware y red, entornos, políticas de seguridad.
- Código fuente: Archivos de despliegue: instaladores, Dockerfile, docker-compose, manifiestos de Kubernetes, pipelines, cadenas de conexión.
- Base de datos: Motor, versión, servidor o servicio donde corre y puerto.

## Qué tenés que dibujar
- Nodos como cubos 3D con estereotipo («device», «executionEnvironment», «cloud service»).
- Artefactos dentro de cada nodo («artifact»: ejecutables, paquetes, contenedores, esquemas de base).
- Zonas o redes como marcos (DMZ, red interna, nube, cliente).
- Comunicaciones entre nodos con el protocolo y el puerto cuando importan.

## Reglas de notación
- Cada artefacto está en el nodo donde realmente se instala.
- Las comunicaciones indican protocolo; si cruzan zonas de seguridad, se ve qué zona cruzan.
- Un diagrama por entorno si los entornos difieren.

## Criterios de diseño de este diagrama
- De izquierda a derecha: cliente → servidores de aplicación → datos y servicios externos.
- Cubos del mismo tamaño mínimo; artefactos como fichas dentro del nodo.
- Etiquetas de protocolo en cursiva sobre las líneas.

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
- [ ] Todos los artefactos del sistema están ubicados en algún nodo.
- [ ] Cada comunicación tiene protocolo.
- [ ] Los nodos coinciden con los archivos de despliegue o con el manual de instalación.
- [ ] Las zonas de red reflejan la realidad (o la propuesta) de seguridad.
````

## 5. Reglas de modelado y notación
- Cada artefacto está en el nodo donde realmente se instala.
- Las comunicaciones indican protocolo; si cruzan zonas de seguridad, se ve qué zona cruzan.
- Un diagrama por entorno si los entornos difieren.

## 6. Criterios de diseño visual
- De izquierda a derecha: cliente → servidores de aplicación → datos y servicios externos.
- Cubos del mismo tamaño mínimo; artefactos como fichas dentro del nodo.
- Etiquetas de protocolo en cursiva sobre las líneas.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Biblioteca: una PC de mostrador con navegador web se conecta por HTTPS a un servidor de aplicaciones (con el paquete de la aplicación), que usa un servidor de base de datos por TCP y un servidor de correo por SMTP, todo en un centro de datos.

**Resultado esperado:** Un nodo cliente fuera del marco «Centro de datos», tres nodos adentro con sus artefactos y tres comunicaciones etiquetadas (HTTPS, TCP 5432, SMTP).

![Diagrama de despliegue de ejemplo](../examples/output/12-despliegue.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/12-despliegue.json`](../examples/specs/12-despliegue.json); el SVG editable, en [`examples/output/12-despliegue.svg`](../examples/output/12-despliegue.svg).

## 8. Checklist de validación
- [ ] Todos los artefactos del sistema están ubicados en algún nodo.
- [ ] Cada comunicación tiene protocolo.
- [ ] Los nodos coinciden con los archivos de despliegue o con el manual de instalación.
- [ ] Las zonas de red reflejan la realidad (o la propuesta) de seguridad.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Mezclar componentes lógicos con nodos físicos. | En despliegue, los componentes aparecen como artefactos dentro de nodos. |
| Omitir la base de datos o los servicios externos. | Todo lo que el sistema necesita para correr tiene que estar. |
| Un solo diagrama para todos los entornos cuando difieren. | Hacé uno por entorno o marcá las diferencias. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `deployment` (ver [especificaciones](../guias/especificaciones-json.md#deployment)) y ejecutá:

```bash
python -m sdkit render mi-despliegue.json -o salida/
```

---
[← Diagrama de arquitectura de software](11-arquitectura.md) · [Índice](../README.md#diagramas)
