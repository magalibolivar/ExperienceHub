# Prompt maestro

Usalo cuando quieras que Claude Design arme **el conjunto de diagramas** de un sistema (o de una parte), en lugar de uno solo. El prompt lo guía por toda la [metodología](../guias/metodologia.md): entiende el contexto, elige qué diagramas hacen falta, extrae un modelo común, dibuja cada diagrama con la misma identidad visual y cruza todo para que no haya contradicciones entre ellos.

Para un diagrama suelto conviene más el prompt de su [ficha](../README.md#diagramas). El prompt maestro funciona solo: no necesita el resto del kit.

## Cómo usarlo
1. Completá la [plantilla de contexto del proyecto](../plantillas/contexto-del-proyecto.md), o al menos los marcadores de abajo.
2. Juntá las fuentes: documentación, requisitos, código, esquema de base. No hace falta tenerlas todas.
3. Si tenés una identidad visual propia, adjuntá tu [guía de identidad visual](../guias/identidad-visual.md) o tu tema JSON.
4. Pegá el prompt en Claude Design, reemplazá los `{{MARCADORES}}` y enviá.
5. Revisá el inventario que te propone antes de que dibuje: es el momento más barato para corregir el alcance.

## Prompt

````text
Actuá como arquitecto de software, analista funcional y diseñador de información. Tu tarea es producir en Claude Design el conjunto de diagramas de ingeniería de software de un sistema, consistentes entre sí, fieles a las fuentes y con una identidad visual única.

# 1. Contexto
<contexto>
{{PEGAR_ACA_LA_PLANTILLA_DE_CONTEXTO_COMPLETA}}
</contexto>

Si no tenés la plantilla, usá estos datos mínimos:
- Sistema: {{NOMBRE_DEL_SISTEMA}}
- Qué hace: {{DESCRIPCION_DEL_SISTEMA}}
- Alcance: {{ALCANCE | todo el sistema}}
- Etapa: {{ETAPA}} (análisis inicial / diseño / implementado)
- Público: {{PUBLICO}}
- Idioma de las etiquetas: {{IDIOMA | español}}
- Diagramas pedidos: {{DIAGRAMAS | los que correspondan según la etapa}}

# 2. Fuentes
Tipo de fuentes: {{TIPO_DE_FUENTES}}.
Prioridad si se contradicen: {{PRIORIDAD | código y esquema real > documentación aprobada > borradores > supuestos}}.
<fuentes>
{{PEGAR_ACA_LAS_FUENTES}}
</fuentes>

# 3. Forma de trabajo (seguí este orden y no te saltees pasos)

## Paso 1 · Entender y preguntar
Leé todo. Si falta algo que cambia el resultado (alcance, roles, la arquitectura), hacé hasta 5 preguntas concretas y esperá la respuesta. Si no falta nada, seguí.

## Paso 2 · Inventario
Proponé la lista de diagramas, cada uno con: código, nombre, tipo, alcance, fuente principal y para qué sirve. Usá esta guía:
- Análisis inicial: roles y responsabilidades, entrada-comportamiento-salida, casos de uso, actividad, modelo conceptual y estados de las entidades con ciclo de vida.
- Diseño: lo anterior más secuencia por caso de uso, clases, DER, componentes y arquitectura.
- Implementado: todo lo anterior relevado del código y del esquema real, más despliegue.
No incluyas diagramas que no aporten al público indicado. Mostrame el inventario y esperá mi confirmación antes de dibujar.

## Paso 3 · Modelo común
Antes de dibujar, armá y mostrame en texto un glosario único con:
- actores y roles;
- procesos y casos de uso (con código y nombre);
- entidades y conceptos;
- clases y métodos (si hay código);
- tablas y columnas (si hay esquema);
- estados;
- componentes y nodos.
Cada elemento lleva su fuente ([doc], [código], [BD]) o la marca [supuesto]. Todos los diagramas usan exactamente estos nombres.

## Paso 4 · Dibujo
Dibujá cada diagrama del inventario en su propio artboard, con el nombre «código – título». Respetá la notación UML 2.5 (o la notación de cada tipo) y estas reglas:
- Casos de uso: verbo en infinitivo + objeto; «include» del caso base al incluido; «extend» del caso opcional al base, con su condición.
- Actividad: carriles por rol; un inicio y finales en todos los caminos; condición escrita en cada salida de los rombos; flechas ortogonales.
- Secuencia: participantes ordenados por capa; mensajes numerados con el nombre real de la operación; retornos punteados; fragmentos con condición.
- Clases: tres compartimientos; visibilidad y tipos; herencia con triángulo hacia el padre; multiplicidades en ambos extremos.
- Modelo conceptual: solo conceptos del negocio, sin métodos ni tipos; asociaciones con verbo y multiplicidad.
- DER: PK, FK y UK marcadas; cardinalidad coherente con nulos y unicidad; generado del esquema real si existe.
- Roles: rol + responsabilidad; flechas con lo que se entregan.
- Entrada-comportamiento-salida: tres columnas; cada salida justificada por un comportamiento.
- Estados: inicial y finales; transiciones «evento [condición] / acción»; estados con nombre de situación.
- Componentes: estereotipo «component»; interfaces provistas; dependencias del que usa al usado.
- Arquitectura: capas o contenedores con responsabilidad; flechas que respetan el estilo arquitectónico.
- Despliegue: nodos 3D con estereotipo; artefactos dentro; protocolo en cada comunicación.

## Paso 5 · Identidad visual
Si te adjunto una guía o un tema, usalo. Si no:
- Fuente Inter. Título 26 px en negrita y subtítulo 14 px en gris.
- Colores: texto #2B2B2B · líneas #7A736B · acento #AC421D · encabezados #F8E1D6 · relleno #FDF3EE · bordes #EDC6B4 · tablas #C4512B · notas #E4F0DC · fondo blanco.
- Esquinas de 12 px, trazos de 1,5 a 2 px, sin sombras ni degradés.
- 48 px de margen. Ninguna línea cruza textos ni cajas. Tiene que leerse en blanco y negro.
Todos los artboards comparten estilo, escala tipográfica y tamaño de elementos.

## Paso 6 · Validación cruzada
Al terminar, verificá y mostrame una tabla con ✔ / ✘ y el detalle:
- los actores de casos de uso = los carriles de actividad = los roles;
- cada caso de uso de negocio tiene su actividad o su secuencia (según la etapa);
- cada mensaje de las secuencias existe como operación en el diagrama de clases (y en el código, si lo tengo);
- las entidades de clases ≈ los conceptos del modelo conceptual ≈ las tablas del DER;
- los estados = los valores del campo de estado en el código o en la base;
- los componentes y nodos = los proyectos y archivos de despliegue reales;
- no hay nombres distintos para la misma cosa.
Después, listá los supuestos que quedaron y las preguntas abiertas.

# 4. Entrega
- Un artboard por diagrama, en el orden del inventario, con SVG vectorial editable (textos como texto).
- Un artboard final «Índice» con el inventario y, para cada diagrama, su propósito y su fuente.
- En el chat: el glosario, la tabla de validación cruzada, los supuestos y las preguntas abiertas.
No inventes nombres: lo que no esté en las fuentes se marca como [supuesto] o se pregunta.
````

## Variantes rápidas
- **Solo análisis:** cambiá `{{DIAGRAMAS}}` por «roles, entrada-comportamiento-salida, casos de uso, actividad, modelo conceptual y estados».
- **Ingeniería inversa de un sistema existente:** poné `{{ETAPA}} = implementado` y `{{PRIORIDAD}} = código y esquema real > todo lo demás`, y pegá el código de los puntos de entrada, servicios y repositorios, más el esquema de la base.
- **Un módulo:** poné el módulo en `{{ALCANCE}}` y pegá solo sus fuentes. Mantené el glosario general si ya existe, para que los nombres coincidan con el resto.
