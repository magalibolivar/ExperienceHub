# Guía de identidad visual

Una identidad visual común hace que doce diagramas distintos se lean como un solo documento. Esta guía define el estilo por defecto del kit y cómo cambiarlo. Se aplica igual en los prompts de Claude Design y en los scripts.

## Principios
1. **El color tiene un rol, no un adorno.** Cada color de la paleta cumple una función (texto, borde, acento, nota). Si cambiás un color, cambia esa función en todos los diagramas a la vez.
2. **Legible en blanco y negro.** Ningún significado depende solo del color: la forma, el trazo (continuo o punteado) y el texto ya dicen qué es cada cosa.
3. **Nada cruza el texto.** Las líneas no atraviesan cajas ni etiquetas. Si pasa, se reubica el elemento; no se achica la letra.
4. **Una idea por caja.** Textos cortos; lo largo va a una nota o al documento.
5. **Sin decoración.** Sin sombras, degradés, texturas ni íconos que no sean notación.

## Tokens de color (tema «terracota», por defecto)

| Rol | Clave | Valor | Dónde se usa |
|---|---|---|---|
| Texto | `ink` | `#2B2B2B` | Nombres, atributos, mensajes |
| Texto secundario | `sub` | `#5F5B56` | Subtítulos, etiquetas de flechas, descripciones |
| Líneas | `line` | `#7A736B` | Asociaciones, mensajes, transiciones |
| Flujo | `flow` | `#8C857D` | Flujo de control en actividad |
| Acento | `accent` | `#AC421D` | Nombres de clases y estados, títulos de carriles y grupos, multiplicidades |
| Encabezado | `hdr` | `#F8E1D6` | Encabezado de cajas, rombos, participantes |
| Relleno | `act` | `#FDF3EE` | Acciones, casos de uso, componentes |
| Borde | `bd` | `#EDC6B4` | Borde de cajas |
| Carril / grupo | `lane` | `#EFE4DC` | Bordes de carriles, columnas y marcos |
| Alternado | `alt` | `#FBF7F4` | Fondo de carriles pares |
| Tabla | `tbl` | `#C4512B` | Encabezado de tablas del DER, numeración de mensajes |
| Texto sobre tabla | `tblText` | `#FFFFFF` | Nombre de la tabla |
| Gris | `grey` | `#EDEAE6` | Pestañas de fragmentos, enumeraciones |
| Punteado | `dash` | `#BDB3A8` | Líneas de vida, fragmentos, reglas |
| Nota | `noteBg` / `noteFold` / `noteTx` / `noteLn` | `#E4F0DC` / `#B9D3A6` / `#2F4A22` / `#7FA563` | Notas y salidas |
| Fondo | `bg` | `#FFFFFF` | Fondo del lienzo |

Temas incluidos en [`themes/`](../themes): `terracota` (por defecto), `azul` y `monocromo` (para imprimir).

## Tipografía

| Elemento | Tamaño | Peso |
|---|---|---|
| Título del diagrama | 26 px | 700 |
| Subtítulo | 14 px | 400, color `sub` |
| Nombre de caja, clase o estado | 14–15 px | 700 |
| Texto de cajas y atributos | 13–13,5 px | 400–600 |
| Etiquetas de líneas, condiciones, notas | 12–12,5 px | 400, cursiva para verbos y condiciones |
| Estereotipos («component», «interface») | 11 px | 400 |

Fuente por defecto: **Inter** (licencia SIL Open Font). Funciona cualquier sans serif legible con buenas cifras; si cambiás la fuente, cambiala en todo el conjunto.

## Formas y trazos
- **Radio:** 12 px en cajas, 14 px en acciones, 22 px en estados.
- **Trazos:** 1,5–2 px las relaciones; 1–1,2 px los bordes de cajas.
- **Continuo:** asociaciones, mensajes, flujos y transiciones.
- **Punteado:** retornos, dependencias, «include» y «extend», realización y líneas de vida.
- **Puntas:** llena para mensajes, flujos y transiciones; abierta para retornos y dependencias; triángulo hueco para herencia y realización; rombo hueco o lleno para agregación y composición.

## Espaciado y composición
- Margen exterior de 48 px; al menos 40 px entre elementos vecinos.
- Dirección de lectura natural: izquierda a derecha o arriba hacia abajo.
- Alinear a una grilla: los elementos del mismo nivel comparten eje.
- El título y el subtítulo arriba a la izquierda, siempre en la misma posición.
- Si un diagrama no entra en una pantalla (~1600 px de ancho) sin achicar la letra, se divide.

## Cómo personalizarla

**En Claude Design.** Reemplazá el bloque «Estilo visual» de cualquier prompt por el tuyo, con la misma estructura (fuente, colores por rol, formas, márgenes, regla de blanco y negro). Otra opción es adjuntar esta guía editada y pedir: «usá la guía de identidad visual adjunta para todos los diagramas».

Bloque para copiar y editar:

```text
## Estilo visual
- Fuente: {{FUENTE}}. Título {{26}} px negrita; subtítulo {{14}} px; texto {{13}} px; etiquetas {{12}} px.
- Colores por rol: texto {{#}} · secundario {{#}} · líneas {{#}} · acento {{#}} · encabezados {{#}} · relleno {{#}} · bordes {{#}} · tablas {{#}} · notas {{#}} · fondo {{#}}.
- Esquinas de {{12}} px; trazos de {{1,5–2}} px; sin sombras ni degradés.
- Margen de {{48}} px. Ninguna línea cruza textos. Legible en blanco y negro.
```

**En los scripts.** Copiá `themes/terracota.json` con otro nombre, cambiá los valores y usá `--theme ruta/al/tema.json`. Las claves faltantes toman el valor por defecto.

```json
{
  "name": "mi-marca",
  "font_family": "Inter",
  "colors": { "accent": "#0B6E4F", "hdr": "#D8F0E6", "act": "#F1FAF6", "bd": "#A9D8C4", "tbl": "#138A61" }
}
```

## Accesibilidad
- Contraste de al menos 4,5:1 entre el texto y su fondo (los valores por defecto lo cumplen).
- No usar rojo y verde como única diferencia.
- Verificá cada diagrama con el tema `monocromo` o con una vista previa en escala de grises.
