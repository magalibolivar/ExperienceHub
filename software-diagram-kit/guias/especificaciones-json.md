# Formato de las especificaciones JSON

Los scripts ([`scripts/sdkit`](../scripts)) dibujan cada diagrama a partir de un archivo JSON. Todos comparten estas claves:

| Clave | Obligatoria | Descripción |
|---|---|---|
| `type` | sí | Tipo de diagrama: `usecase`, `activity`, `sequence`, `class`, `conceptual`, `er`, `roles`, `ibo`, `state`, `component`, `architecture`, `deployment`. |
| `title` | no | Título que se dibuja arriba. |
| `subtitle` | no | Subtítulo (por ejemplo, el tipo de diagrama). |
| `output` | no | Nombre del archivo de salida, sin extensión. Por defecto, el nombre del JSON. |
| `direction` | no | Dirección del layout: `LR` (izquierda a derecha), `TB` (arriba hacia abajo), `RL` o `BT`. |
| `splines` | no | Forma de las líneas: `ortho` (ortogonales), `spline` (curvas) o `polyline`. |

Los identificadores (`id`) son internos: sirven para conectar elementos y no se dibujan. Lo que se ve es `name` o `label`. Si una referencia apunta a un `id` que no existe, el comando avisa el error y no dibuja.

Validá sin dibujar con `python -m sdkit check archivo.json`. Hay un ejemplo completo de cada tipo en [`examples/specs`](../examples/specs).

---

## usecase
```json
{
  "type": "usecase",
  "system": "Nombre del sistema (límite)",
  "actors":    [{ "id": "a1", "name": "Rol", "side": "left | right" }],
  "usecases":  [{ "id": "u1", "name": "Verbo + objeto", "group": "Subsistema (opcional)" }],
  "relations": [{ "from": "a1", "to": "u1", "kind": "association | include | extend | generalization", "label": "opcional" }],
  "notes":     [{ "target": "u1", "text": "Condición o aclaración" }]
}
```
- `include`: `from` = caso base, `to` = caso incluido. `extend`: `from` = caso que extiende, `to` = caso base.
- `generalization`: `from` = hijo, `to` = padre.
- `side: "right"` ubica actores secundarios (sistemas externos) a la derecha.

## activity
```json
{
  "type": "activity",
  "lanes": ["Rol A", "Rol B", "Sistema"],
  "widths": [420, 420, 420],
  "nodes": [
    { "id": "i", "kind": "start",    "lane": "Rol A" },
    { "id": "x", "kind": "action",   "lane": "Rol A", "label": "Hacer algo", "sub": "detalle opcional" },
    { "id": "d", "kind": "decision", "lane": "Sistema", "label": "¿Pregunta?" },
    { "id": "f", "kind": "end",      "lane": "Rol B" },
    { "id": "n", "kind": "note",     "lane": "Sistema", "label": "Regla", "sub": "texto" }
  ],
  "flows": [{ "from": "i", "to": "x" }, { "from": "d", "to": "f", "label": "No", "ports": "rt" }]
}
```
- `row` (opcional en cada nodo): fila de la grilla. Si falta, se calcula sola recorriendo los flujos. Fijala a mano cuando una flecha cruce una acción.
- `dx` (opcional): corrimiento horizontal dentro del carril, en px.
- `ports` (opcional en cada flujo): lado de salida y de entrada, con dos letras de `t` (arriba), `b` (abajo), `l` (izquierda) y `r` (derecha). Por ejemplo, `"rt"` sale por la derecha y entra por arriba.

## sequence
Dos formas equivalentes. **Con texto** (subconjunto de PlantUML o Mermaid):
```json
{ "type": "sequence", "source": "actor U\nparticipant \"Pantalla\" as P\nU -> P: abrir()\nP --> U: vista" }
```
**Estructurada:**
```json
{
  "type": "sequence",
  "participants": [{ "id": "P", "name": "Pantalla", "kind": "actor | participant | database" }],
  "steps": [
    { "from": "U", "to": "P", "text": "operacion(param)" },
    { "from": "P", "to": "U", "text": "resultado", "return": true },
    { "alt": [{ "guard": "condición", "steps": [] }, { "guard": "si no", "steps": [] }] },
    { "loop": { "guard": "para cada ítem", "steps": [] } },
    { "note": "Aclaración", "right": "P" },
    { "ref": "Otro diagrama", "over": ["P", "S"] },
    { "separator": "Fase 2" }
  ]
}
```
También se aceptan `opt`, `par`, `critical` y `break`. En el texto: `->` mensaje, `-->` retorno, `alt/else/end`, `loop/end`, `note right of X: …`, `ref over A, B: …`, `== separador ==`.

## class
```json
{
  "type": "class",
  "show_methods": true,
  "classes": [
    { "id": "C", "name": "Clase", "package": "Capa o paquete", "stereotype": "opcional",
      "abstract": false, "kind": "class | interface | enum",
      "attributes": ["- nombre: Tipo"], "methods": ["+ operacion(p: Tipo): Retorno"], "values": ["solo para enum"] }
  ],
  "relations": [
    { "from": "A", "to": "B", "kind": "association | aggregation | composition | inheritance | realization | dependency | navigable",
      "label": "opcional", "from_mult": "1", "to_mult": "0..*" }
  ]
}
```
- `inheritance`: `from` = hija, `to` = padre. `realization`: `from` = clase, `to` = interfaz.
- `aggregation` y `composition`: `from` = el todo (lleva el rombo), `to` = la parte.

## conceptual
```json
{
  "type": "conceptual",
  "concepts": [{ "id": "C", "name": "Concepto", "attributes": ["atributo de negocio"] }],
  "associations": [{ "from": "A", "to": "B", "verb": "verbo", "from_mult": "1", "to_mult": "0..*", "kind": "association | generalization" }]
}
```

## er
```json
{
  "type": "er",
  "tables": [
    { "name": "Tabla", "columns": [
      { "name": "Id", "type": "int", "key": "PK" },
      { "name": "IdOtra", "type": "int", "references": "Otra", "nullable": false, "unique": false, "verb": "pertenece a" },
      { "name": "Codigo", "type": "varchar(10)", "key": "UK" }
    ]}
  ],
  "relations": [{ "from": "Padre", "to": "Hija", "verb": "opcional", "from_card": "1", "to_card": "0..*" }],
  "enums": [{ "name": "Estado", "values": ["A", "B"] }],
  "rules": [{ "title": "Regla", "text": "Descripción" }]
}
```
- Las relaciones se deducen de `references`. La cardinalidad sale de `nullable` y `unique`; para forzar otra, usá `"cardinality": ["1", "0..1"]` en la columna.
- `relations` agrega relaciones que el esquema no expresa (por ejemplo, de negocio).

## roles
```json
{
  "type": "roles",
  "roles": [{ "id": "r1", "name": "Rol", "description": "Responsabilidad principal" }],
  "interactions": [{ "from": "r1", "to": "r2", "label": "qué le entrega o le pide" }],
  "hierarchy": [{ "from": "rolEspecifico", "to": "rolGeneral" }]
}
```

## ibo
```json
{
  "type": "ibo",
  "inputs": ["Entrada"], "behavior": ["Transformación"], "outputs": ["Salida"],
  "labels": ["Entradas", "Comportamiento", "Salidas"]
}
```

## state
```json
{
  "type": "state",
  "states": [{ "id": "s1", "name": "Pendiente", "entry": "opcional", "do": "opcional", "exit": "opcional", "kind": "state | choice" }],
  "transitions": [
    { "from": "[*]", "to": "s1", "event": "crear" },
    { "from": "s1", "to": "s2", "event": "aprobar", "guard": "monto < límite", "action": "notificar" },
    { "from": "s2", "to": "[*]" }
  ]
}
```
`[*]` es el pseudoestado inicial (como origen) o final (como destino).

## component
```json
{
  "type": "component",
  "groups": [{ "name": "Subsistema", "elements": [
    { "id": "c1", "kind": "component", "name": "Componente", "description": "opcional", "stereotype": "component" },
    { "id": "i1", "kind": "interface", "name": "IServicio" },
    { "id": "db", "kind": "datastore", "name": "Base de datos" }
  ]}],
  "components": [],
  "links": [{ "from": "c1", "to": "i1", "kind": "provides | requires | uses | dependency | association | flow | data", "label": "opcional" }]
}
```

## architecture
```json
{
  "type": "architecture",
  "elements": [{ "id": "u", "kind": "actor", "name": "Usuario" }],
  "layers": [
    { "name": "Presentación", "elements": [{ "id": "web", "name": "Aplicación web", "description": "responsabilidad" }] },
    { "name": "Datos", "elements": [{ "id": "db", "kind": "datastore", "name": "Base de datos" }] }
  ],
  "links": [{ "from": "u", "to": "web" }, { "from": "web", "to": "db", "label": "SQL" }]
}
```
Las capas se apilan en el orden en que aparecen. Los tipos de elemento son `box` (por defecto), `component`, `datastore`, `actor`, `interface` y `node`.

## deployment
```json
{
  "type": "deployment",
  "nodes": [{ "id": "pc", "name": "Equipo cliente", "stereotype": "device", "artifacts": ["Navegador"] }],
  "zones": [{ "name": "Centro de datos", "nodes": [
    { "id": "app", "name": "Servidor de aplicaciones", "stereotype": "executionEnvironment", "artifacts": ["app.war"] }
  ]}],
  "links": [{ "from": "pc", "to": "app", "label": "HTTPS" }]
}
```
