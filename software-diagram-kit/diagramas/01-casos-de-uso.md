# Diagrama de casos de uso

> Ficha 01 de 12 · Tipo para los scripts: `usecase` · Ejemplo: [`examples/specs/01-casos-de-uso.json`](../examples/specs/01-casos-de-uso.json)

## 1. Objetivo y propósito
Mostrar qué servicios ofrece el sistema a cada actor, sin explicar cómo se implementan. Delimita el alcance: lo que está dentro del límite del sistema se construye; lo que queda afuera son actores (personas, otros sistemas o el tiempo).

## 2. Cuándo utilizarlo
- Al definir el alcance de un sistema, un módulo o un proceso de negocio.
- Para acordar con usuarios o docentes qué hace cada rol.
- Como índice de la especificación: cada óvalo después tiene su descripción, su secuencia y su pantalla.
- En sistemas ya construidos, para documentar qué funciones están disponibles para cada rol.

**Cuándo no:**
- Para mostrar el orden de los pasos (usá actividad) o la interacción entre objetos (usá secuencia).
- Para listar pantallas o botones: un caso de uso es un objetivo del actor, no un clic.

## 3. Información de entrada necesaria
Sirve cualquiera de estas fuentes, solas o combinadas. Cuanto más avanzado está el proyecto, más peso tienen el código y el esquema real.

| Fuente | Qué aporta |
|---|---|
| Documentación | Lista de actores o roles, objetivos de cada uno, requisitos funcionales, historias de usuario, matriz de permisos. |
| Código fuente | Menú o rutas de la aplicación, controladores o servicios públicos, permisos por rol. |
| Base de datos | Tablas de roles y permisos (si existen), que ayudan a confirmar qué actor accede a qué función. |

## 4. Prompt para Claude Design
Copiá el bloque completo, reemplazá los `{{MARCADORES}}` y pegá tus fuentes dentro de `<fuentes>`. Los marcadores con `|` tienen un valor por defecto: si no los cambiás, se usa ese. El prompt funciona solo, sin el resto del kit.

````text
Actuá como analista y arquitecto de software con criterio de diseño de información. Vas a crear en Claude Design un diagrama de casos de uso claro, correcto y listo para incluir en la documentación de un proyecto.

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
- Documentación: Lista de actores o roles, objetivos de cada uno, requisitos funcionales, historias de usuario, matriz de permisos.
- Código fuente: Menú o rutas de la aplicación, controladores o servicios públicos, permisos por rol.
- Base de datos: Tablas de roles y permisos (si existen), que ayudan a confirmar qué actor accede a qué función.

## Qué tenés que dibujar
- Los actores principales a la izquierda (inician los casos de uso) y los secundarios a la derecha (sistemas externos que participan).
- Un rectángulo con el nombre del sistema o del módulo; todos los casos de uso van adentro.
- Cada caso de uso como un óvalo con un verbo en infinitivo + objeto (ej.: «Registrar pedido»).
- Asociaciones actor–caso de uso con línea continua sin flecha.
- Relaciones «include» y «extend» punteadas, con el estereotipo escrito sobre la línea, y generalizaciones entre actores o casos de uso con triángulo hueco.
- Notas solo para condiciones que no se pueden expresar con la notación (ej.: la condición de un extend).

## Reglas de notación
- Nombre del caso de uso: verbo en infinitivo + objeto, desde el punto de vista del actor.
- «include»: comportamiento obligatorio que se reutiliza. La flecha va del caso base al incluido.
- «extend»: comportamiento opcional o condicional. La flecha va del caso que extiende al caso base, y la condición se escribe.
- Generalización: el hijo hereda y especializa al padre; flecha con triángulo hueco hacia el padre.
- Un actor es un rol, no una persona: «Cajero», no «Juan».
- No se conectan actores entre sí con asociaciones, ni casos de uso entre sí sin estereotipo.

## Criterios de diseño de este diagrama
- Óvalos del mismo color de relleno; el límite del sistema en un marco claro con el título en mayúsculas.
- Dirección de izquierda a derecha: actores principales → casos de uso → actores secundarios.
- Las flechas «include» y «extend» no deben cruzar óvalos; reubicá los casos relacionados uno al lado del otro.
- Si hay más de 12–15 casos de uso, dividilo en un diagrama general y uno por módulo.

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
- [ ] Cada caso de uso empieza con un verbo en infinitivo y representa un objetivo completo del actor.
- [ ] Todo caso de uso está asociado al menos a un actor o es incluido / extendido por otro.
- [ ] Las flechas de «include» salen del caso base; las de «extend», del caso que extiende.
- [ ] No hay pantallas, botones ni pasos sueltos dibujados como casos de uso.
- [ ] Los nombres coinciden con los de la especificación, las secuencias y el menú del sistema.
- [ ] Los actores son roles y coinciden con la matriz de roles y accesos.
````

## 5. Reglas de modelado y notación
- Nombre del caso de uso: verbo en infinitivo + objeto, desde el punto de vista del actor.
- «include»: comportamiento obligatorio que se reutiliza. La flecha va del caso base al incluido.
- «extend»: comportamiento opcional o condicional. La flecha va del caso que extiende al caso base, y la condición se escribe.
- Generalización: el hijo hereda y especializa al padre; flecha con triángulo hueco hacia el padre.
- Un actor es un rol, no una persona: «Cajero», no «Juan».
- No se conectan actores entre sí con asociaciones, ni casos de uso entre sí sin estereotipo.

## 6. Criterios de diseño visual
- Óvalos del mismo color de relleno; el límite del sistema en un marco claro con el título en mayúsculas.
- Dirección de izquierda a derecha: actores principales → casos de uso → actores secundarios.
- Las flechas «include» y «extend» no deben cruzar óvalos; reubicá los casos relacionados uno al lado del otro.
- Si hay más de 12–15 casos de uso, dividilo en un diagrama general y uno por módulo.

Además valen las reglas comunes de la [guía de identidad visual](../guias/identidad-visual.md): tipografía, paleta por roles, márgenes, grosor de líneas y legibilidad en blanco y negro.

## 7. Ejemplo genérico
**Entrada** (dominio de ejemplo: una biblioteca):

> Sistema de biblioteca. Actores: Socio, Bibliotecario y Servicio de correo. El socio busca y reserva libros; el bibliotecario registra préstamos y devoluciones. Registrar un préstamo siempre verifica el estado del socio. Al devolver con atraso se aplica una multa. El sistema avisa los vencimientos por correo.

**Resultado esperado:** Dos actores principales a la izquierda, el Servicio de correo como actor secundario, siete casos de uso dentro del límite «Sistema de biblioteca», un «include» de Registrar préstamo a Verificar estado del socio, un «extend» de Aplicar multa a Registrar devolución con la condición «si hay atraso» y una nota que la aclara.

![Diagrama de casos de uso de ejemplo](../examples/output/01-casos-de-uso.png)

La especificación que genera esta imagen con los scripts está en [`examples/specs/01-casos-de-uso.json`](../examples/specs/01-casos-de-uso.json); el SVG editable, en [`examples/output/01-casos-de-uso.svg`](../examples/output/01-casos-de-uso.svg).

## 8. Checklist de validación
- [ ] Cada caso de uso empieza con un verbo en infinitivo y representa un objetivo completo del actor.
- [ ] Todo caso de uso está asociado al menos a un actor o es incluido / extendido por otro.
- [ ] Las flechas de «include» salen del caso base; las de «extend», del caso que extiende.
- [ ] No hay pantallas, botones ni pasos sueltos dibujados como casos de uso.
- [ ] Los nombres coinciden con los de la especificación, las secuencias y el menú del sistema.
- [ ] Los actores son roles y coinciden con la matriz de roles y accesos.

## 9. Errores frecuentes y cómo evitarlos
| Error | Cómo evitarlo |
|---|---|
| Dibujar pasos como casos de uso («Ingresar DNI», «Presionar Guardar»). | Preguntate si el actor se iría satisfecho después de ese caso. Si no, es un paso de otro caso de uso. |
| Invertir la flecha del «extend». | La flecha sale del caso opcional y apunta al caso base, que no sabe que lo extienden. |
| Usar «include» para todo. | Reservalo para comportamiento obligatorio y compartido por más de un caso. |
| Diagramas con 30 óvalos. | Partilo por módulo o por proceso de negocio y dejá un diagrama general solo con los principales. |
| Actores con nombre propio o con nombre de área. | Usá el rol que cumple respecto del sistema. |

## Generarlo con los scripts (opcional)
Si preferís un resultado reproducible desde datos, describí el diagrama en JSON con el formato `usecase` (ver [especificaciones](../guias/especificaciones-json.md#usecase)) y ejecutá:

```bash
python -m sdkit render mi-casos-de-uso.json -o salida/
```

---
[Índice](../README.md#diagramas) · [Diagrama de actividad →](02-actividad.md)
