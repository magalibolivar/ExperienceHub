"""Constructores de cada tipo de diagrama a partir de una especificación JSON.

Cada función recibe el diccionario de la especificación y devuelve (svg, ancho, alto).
El formato de cada especificación está documentado en docs/especificaciones.md y hay
un ejemplo completo por tipo en examples/specs/.
"""
from collections import defaultdict, deque

from . import seq as _seq
from . import activity as _act
from .core import C, tw, text, mtext, wrap, arrow_head, E
from .graph import (Node, Edge, layout, class_node, usecase_node, actor_node, box_node, note_node, rule_node,
                    role_node, state_node, component_node, interface_node, device_node, choice_node,
                    start_node, end_node)


class SpecError(ValueError):
    pass


def _need(spec, *keys):
    for k in keys:
        if k not in spec:
            raise SpecError(f"Falta la clave «{k}» en la especificación de tipo «{spec.get('type')}».")


def _check_refs(kind, ids, refs):
    bad = sorted({r for r in refs if r not in ids})
    if bad:
        raise SpecError(f"{kind}: hay referencias a identificadores que no existen: {', '.join(bad)}")


# ───────────────────────── casos de uso
def usecase(spec):
    _need(spec, "actors", "usecases")
    nodes, edges, groups = [], [], defaultdict(list)
    for a in spec["actors"]:
        nodes.append(actor_node(a["id"], a.get("name", a["id"])))
    system = spec.get("system")
    for u in spec["usecases"]:
        nodes.append(usecase_node(u["id"], u.get("name", u["id"])))
        g = u.get("group") or system
        if g:
            groups[g].append(u["id"])
    for k, n in enumerate(spec.get("notes", [])):
        nid = f"_note{k}"
        nodes.append(note_node(nid, n.get("title"), n["text"], 280))
        edges.append(Edge(n["target"], nid, "dashed", weight=0))
    ids = {n.id for n in nodes}
    rels = spec.get("relations", [])
    _check_refs("Casos de uso", ids, [r["from"] for r in rels] + [r["to"] for r in rels])
    for r in rels:
        k = r.get("kind", "association")
        if k == "association":
            edges.append(Edge(r["from"], r["to"], "assoc", weight=2))
        elif k == "generalization":          # from = hijo, to = padre
            edges.append(Edge(r["to"], r["from"], "genrev"))
        elif k in ("include", "extend"):
            lab = r.get("label") or f"«{k}»"
            edges.append(Edge(r["from"], r["to"], k, lab, weight=0, constraint=(k == "include")))
        else:
            edges.append(Edge(r["from"], r["to"], "dep", r.get("label"), weight=0))
    clusters = {f"g{i}": (g, mem) for i, (g, mem) in enumerate(groups.items())}
    left = [a["id"] for a in spec["actors"] if a.get("side", "left") == "left"]
    right = [a["id"] for a in spec["actors"] if a.get("side") == "right"]
    if left:   # ningún caso de uso queda a la izquierda de los actores principales
        for u in spec["usecases"]:
            edges.append(Edge(left[0], u["id"], "invis", weight=0))
    return layout(nodes, edges, clusters=clusters, rankdir=spec.get("direction", "LR"),
                  nodesep=0.45, ranksep=0.9, splines=spec.get("splines", "spline"), rank_min=left or None, rank_max=right or None)


# ───────────────────────── actividad
def _auto_rows(nodes, flows):
    ids = [n["id"] for n in nodes]
    succ = defaultdict(list)
    for f in flows:
        succ[f["from"]].append(f["to"])
    starts = [n["id"] for n in nodes if n.get("kind") == "start"] or ids[:1]
    # quitar aristas de retorno (ciclos) con un DFS
    color, back = {}, set()
    def dfs(u):
        color[u] = 1
        for v in succ[u]:
            if color.get(v) == 1:
                back.add((u, v))
            elif v not in color:
                dfs(v)
        color[u] = 2
    for s in starts + ids:
        if s not in color:
            dfs(s)
    indeg = defaultdict(int)
    for u in ids:
        for v in succ[u]:
            if (u, v) not in back:
                indeg[v] += 1
    row = {i: 0 for i in ids}
    q = deque([i for i in ids if indeg[i] == 0])
    while q:
        u = q.popleft()
        for v in succ[u]:
            if (u, v) in back:
                continue
            row[v] = max(row[v], row[u] + 1)
            indeg[v] -= 1
            if indeg[v] == 0:
                q.append(v)
    return row


def activity(spec):
    _need(spec, "lanes", "nodes", "flows")
    lanes = spec["lanes"]
    nodes, flows = spec["nodes"], spec["flows"]
    ids = {n["id"] for n in nodes}
    _check_refs("Actividad", ids, [f["from"] for f in flows] + [f["to"] for f in flows])
    _check_refs("Actividad (carriles)", set(lanes), [n["lane"] for n in nodes])
    auto = _auto_rows(nodes, flows)
    # varios nodos en la misma celda (carril, fila) se reparten a lo ancho
    cell = defaultdict(list)
    for n in nodes:
        r = n.get("row", auto[n["id"]])
        cell[(n["lane"], r)].append(n["id"])
    ren = {n["id"]: ("n_" + n["id"] if n.get("kind") == "note" else n["id"]) for n in nodes}
    kinds = {"start": "s", "action": "a", "decision": "d", "end": "e", "note": "n"}
    tup = []
    for n in nodes:
        r = n.get("row", auto[n["id"]])
        dx = n.get("dx")
        if dx is None:
            grp = cell[(n["lane"], r)]
            dx = (grp.index(n["id"]) - (len(grp) - 1) / 2) * 240 if len(grp) > 1 else 0
        k = kinds.get(n.get("kind", "action"))
        if not k:
            raise SpecError(f"Actividad: tipo de nodo desconocido «{n.get('kind')}» en «{n['id']}».")
        tup.append((k, ren[n["id"]], n["lane"], r, n.get("label"), n.get("sub"), dx))
    widths = spec.get("widths")
    if not widths:
        per = defaultdict(int)
        for (ln, r), g in cell.items():
            per[ln] = max(per[ln], len(g))
        widths = [max(380, 250 * per[l] + 60) for l in lanes]
    fl = []
    lane_of = {n["id"]: lanes.index(n["lane"]) for n in nodes}
    kind_of = {n["id"]: n.get("kind", "action") for n in nodes}
    for f in flows:
        ports = f.get("ports")
        a, b = f["from"], f["to"]
        if not ports and kind_of[a] == "decision" and lane_of[a] != lane_of[b]:
            ports = ("l" if lane_of[b] < lane_of[a] else "r") + "t"
        t = (ren[a], ren[b], f.get("label"), ports, f.get("x"))
        fl.append(t)
    return _act.build(dict(lanes=lanes, widths=widths, nodes=tup, flows=fl))


# ───────────────────────── secuencia
def _steps_to_puml(steps, out, ind=""):
    for s in steps:
        if "alt" in s or "opt" in s or "loop" in s or "par" in s or "critical" in s or "break" in s:
            kind = next(k for k in ("alt", "opt", "loop", "par", "critical", "break") if k in s)
            secs = s[kind]
            if isinstance(secs, dict):
                secs = [secs]
            for i, sec in enumerate(secs):
                head = kind if i == 0 else ("and" if kind == "par" else "else")
                out.append(f"{ind}{head} {sec.get('guard', '')}".rstrip())
                _steps_to_puml(sec.get("steps", []), out, ind + "  ")
            out.append(f"{ind}end")
        elif "note" in s:
            who = s.get("over") or s.get("right") or s.get("left")
            pos = "over" if "over" in s else ("right of" if "right" in s else "left of")
            who = ", ".join(who) if isinstance(who, list) else who
            out.append(f"{ind}note {pos} {who}: " + s["note"].replace("\n", "\\n"))
        elif "ref" in s:
            out.append(f"{ind}ref over {', '.join(s['over'])}: {s['ref']}")
        elif "separator" in s:
            out.append(f"{ind}== {s['separator']} ==")
        else:
            arr = "-->" if s.get("return") else "->"
            out.append(f"{ind}{s['from']} {arr} {s['to']}: " + s.get("text", "").replace("\n", "\\n"))


def sequence(spec):
    if "source" in spec:
        src = spec["source"]
    else:
        _need(spec, "participants", "steps")
        lines = []
        for p in spec["participants"]:
            k = p.get("kind", "participant")
            lines.append(f'{k} "{p.get("name", p["id"])}" as {p["id"]}')
        _steps_to_puml(spec["steps"], lines)
        src = "\n".join(lines)
    m = _seq.parse(src)
    if not m["order"]:
        raise SpecError("Secuencia: no se encontró ningún participante ni mensaje.")
    return _seq.layout_and_draw(m)


# ───────────────────────── clases y modelo conceptual
_REL = {"association": "assoc", "aggregation": "agg", "composition": "comp", "dependency": "dep",
        "navigable": "nav"}


def _rel_edges(rels):
    edges = []
    for r in rels:
        k = r.get("kind", "association")
        if k == "inheritance" or k == "generalization":   # from = hija, to = padre
            edges.append(Edge(r["to"], r["from"], "genrev"))
        elif k == "realization":                            # from = clase, to = interfaz
            edges.append(Edge(r["to"], r["from"], "realrev"))
        else:
            edges.append(Edge(r["from"], r["to"], _REL.get(k, "assoc"), r.get("label"),
                              ta=r.get("from_mult"), hb=r.get("to_mult")))
    return edges


def classes(spec):
    _need(spec, "classes")
    show_m = spec.get("show_methods", True)
    nodes, groups = [], defaultdict(list)
    for c in spec["classes"]:
        st = c.get("stereotype")
        if c.get("kind") == "interface":
            st = st or "interface"
        if c.get("kind") == "enum":
            nodes.append(class_node(c["id"], c.get("name", c["id"]), c.get("values", []), stereo="enumeration",
                                    style="enum"))
        else:
            nodes.append(class_node(c["id"], c.get("name", c["id"]), c.get("attributes", []), c.get("methods", []),
                                    stereo=st, italic=bool(c.get("abstract")), show_methods=show_m))
        if c.get("package"):
            groups[c["package"]].append(c["id"])
    rels = spec.get("relations", [])
    _check_refs("Clases", {n.id for n in nodes}, [r["from"] for r in rels] + [r["to"] for r in rels])
    clusters = {f"p{i}": (g, mem) for i, (g, mem) in enumerate(groups.items())}
    return layout(nodes, _rel_edges(rels), clusters=clusters or None, rankdir=spec.get("direction", "TB"),
                  nodesep=0.8, ranksep=1.0, splines=spec.get("splines", "ortho"))


def conceptual(spec):
    _need(spec, "concepts")
    nodes = [class_node(c["id"], c.get("name", c["id"]), c.get("attributes", []), style="concept")
             for c in spec["concepts"]]
    rels = spec.get("associations", [])
    _check_refs("Modelo conceptual", {n.id for n in nodes}, [r["from"] for r in rels] + [r["to"] for r in rels])
    edges = []
    for r in rels:
        if r.get("kind") == "generalization":
            edges.append(Edge(r["to"], r["from"], "genrev"))
        else:
            edges.append(Edge(r["from"], r["to"], "assoc", r.get("verb") or r.get("label"),
                              ta=r.get("from_mult"), hb=r.get("to_mult")))
    return layout(nodes, edges, rankdir=spec.get("direction", "LR"), nodesep=0.9, ranksep=1.6, splines=spec.get("splines", "spline"))


# ───────────────────────── DER
def er(spec):
    _need(spec, "tables")
    nodes, edges = [], []
    names = {t["name"] for t in spec["tables"]}
    for t in spec["tables"]:
        rows = []
        for c in t["columns"]:
            key = c.get("key")
            if key == "PK" and c.get("references"):
                key = "PFK"
            if not key and c.get("references"):
                key = "FK"
            ty = c.get("type", "") + ("?" if c.get("nullable") and key not in ("PK", "PFK") else "")
            rows.append((c["name"], ty, key))
        nodes.append(class_node(t["name"], t["name"], rows, style="table"))
    seen = set()
    for t in spec["tables"]:
        for c in t["columns"]:
            ref = c.get("references")
            if not ref:
                continue
            ref_t = ref.split(".")[0]
            if ref_t not in names:
                raise SpecError(f"DER: la columna {t['name']}.{c['name']} referencia a «{ref_t}», que no está en la lista de tablas.")
            one = "0..1" if c.get("nullable") else "1"
            many = "0..1" if c.get("unique") or (c.get("key") == "PK" and sum(1 for x in t["columns"] if x.get("key") == "PK") == 1) else "0..*"
            card = c.get("cardinality")
            if card:
                one, many = card
            edges.append(Edge(ref_t, t["name"], "rel", c.get("verb"), ta=one, hb=many,
                              weight=0 if (ref_t, t["name"]) in seen else 1))
            seen.add((ref_t, t["name"]))
    for r in spec.get("relations", []):        # relaciones explícitas, además de las FK
        edges.append(Edge(r["from"], r["to"], "rel", r.get("verb"), ta=r.get("from_card"), hb=r.get("to_card")))
    linked = {e.a for e in edges} | {e.b for e in edges}
    lone = [t["name"] for t in spec["tables"] if t["name"] not in linked]
    svg, W, H = layout(nodes, edges, rankdir=spec.get("direction", "LR"), nodesep=0.9, ranksep=2.0,
                       pack=lone if len(lone) > 2 else None, pack_k=3, splines=spec.get("splines", "ortho"))
    extra, y = [], H + 30
    if spec.get("enums"):
        extra.append(text(0, y + 4, "Enumeraciones", 13, 700, C["accent"]))
        y += 18
        x, mh = 0, 0
        for en in spec["enums"]:
            n = class_node(en["name"], en["name"], en["values"], style="enum")
            if x + n.w > max(W, 900):
                x, y, mh = 0, y + mh + 16, 0
            extra.append(n.draw(x, y))
            x += n.w + 20
            mh = max(mh, n.h)
        y += mh + 10
        W = max(W, 900)
    if spec.get("rules"):
        x, mh = 0, 0
        for r in spec["rules"]:
            n = rule_node("r", r["title"], r["text"], 340)
            extra.append(n.draw(x, y))
            x += 360
            mh = max(mh, n.h)
        y += mh + 10
    return svg + "".join(extra), W, (y if extra else H)


# ───────────────────────── roles y responsabilidades
def roles(spec):
    _need(spec, "roles")
    nodes = [role_node(r["id"], r.get("name", r["id"]), r.get("description", "")) for r in spec["roles"]]
    inter = spec.get("interactions", [])
    _check_refs("Roles", {n.id for n in nodes}, [i["from"] for i in inter] + [i["to"] for i in inter])
    edges = [Edge(i["from"], i["to"], "arrow", "\n".join(wrap(i.get("label", ""), 220, 12.5)) or None)
             for i in inter]
    for h in spec.get("hierarchy", []):   # from = rol específico, to = rol general
        edges.append(Edge(h["to"], h["from"], "genrev"))
    return layout(nodes, edges, rankdir=spec.get("direction", "LR"), nodesep=0.9, ranksep=1.8, splines=spec.get("splines", "spline"))


# ───────────────────────── entrada, comportamiento y salida
def ibo(spec):
    _need(spec, "inputs", "behavior", "outputs")
    labels = spec.get("labels", ["Entradas", "Comportamiento", "Salidas"])
    cols = [(labels[0], spec["inputs"]), (labels[1], spec["behavior"]), (labels[2], spec["outputs"])]
    CW, GAPX = 300, 90
    o, hdr = [], 44
    y0 = hdr + 24
    heights, built = [], []
    for k, (t, items) in enumerate(cols):
        x, y, boxes = k * (CW + GAPX), y0, []
        for it in items:
            lines = wrap(it, CW - 56, 13.5, 600 if k == 1 else 500)
            h = len(lines) * 18 + 24
            boxes.append((x + 20, y, CW - 40, h, lines))
            y += h + 14
        heights.append(y)
        built.append((t, boxes))
    H = max(heights) + 10
    for k, (t, boxes) in enumerate(built):
        x = k * (CW + GAPX)
        fill = C["alt"] if k == 1 else C["bg"]
        o.append(f'<rect x="{x}" y="0" width="{CW}" height="{H}" rx="12" fill="{fill}" stroke="{C["lane"]}" stroke-width="1.2"/>')
        o.append(f'<path d="M{x},{hdr} V12 a12,12 0 0 1 12,-12 H{x+CW-12} a12,12 0 0 1 12,12 V{hdr} Z" fill="{C["act"]}" stroke="{C["lane"]}" stroke-width="1.2"/>')
        o.append(text(x + CW / 2, 28, t.upper(), 13, 700, C["accent"], "middle", ls="0.6"))
        for (bx, by, bw, bh, lines) in boxes:
            if k == 1:
                o.append(f'<rect x="{bx}" y="{by}" width="{bw}" height="{bh}" rx="14" fill="{C["act"]}" stroke="{C["bd"]}"/>')
                o.append(mtext(bx + bw / 2, by + 22, lines, 13.5, 600, C["ink"], "middle", 18))
            else:
                f = 12
                o.append(f'<path d="M{bx},{by} h{bw-f} l{f},{f} v{bh-f} h-{bw} z" fill="{C["noteBg"] if k == 2 else C["bg"]}" '
                         f'stroke="{C["noteLn"] if k == 2 else C["bd"]}" stroke-width="1"/>')
                o.append(mtext(bx + 14, by + 22, lines, 13.5, 500, C["noteTx"] if k == 2 else C["ink"], "start", 18))
    for k in range(2):
        xa, xb, ym = k * (CW + GAPX) + CW + 8, (k + 1) * (CW + GAPX) - 8, H / 2
        o.append(f'<path d="M{xa},{ym} H{xb}" stroke="{C["flow"]}" stroke-width="2.5"/>' + arrow_head(xb, ym, 1, 0, "fill", C["flow"], 12))
    return "".join(o), 3 * CW + 2 * GAPX, H


# ───────────────────────── estados
def state(spec):
    _need(spec, "states", "transitions")
    nodes, edges = [], []
    for s in spec["states"]:
        if s.get("kind") == "choice":
            nodes.append(choice_node(s["id"]))
        else:
            nodes.append(state_node(s["id"], s.get("name", s["id"]), s.get("entry"), s.get("do"), s.get("exit")))
    ids = {n.id for n in nodes}
    _check_refs("Estados", ids | {"[*]"}, [t["from"] for t in spec["transitions"]] + [t["to"] for t in spec["transitions"]])
    k_init = k_end = 0
    for t in spec["transitions"]:
        a, b = t["from"], t["to"]
        if a == "[*]":
            k_init += 1
            a = f"_ini{k_init}"
            nodes.append(start_node(a))
        if b == "[*]":
            k_end += 1
            b = f"_fin{k_end}"
            nodes.append(end_node(b))
        lab = t.get("event", "")
        if t.get("guard"):
            lab += f" [{t['guard']}]"
        if t.get("action"):
            lab += f" / {t['action']}"
        edges.append(Edge(a, b, "trans", "\n".join(wrap(lab.strip(), 200, 12.5)) or None))
    return layout(nodes, edges, rankdir=spec.get("direction", "LR"), nodesep=0.7, ranksep=1.3, splines=spec.get("splines", "spline"))


# ───────────────────────── componentes, arquitectura y despliegue
def _datastore_node(id, name, sub=None):
    lines = wrap(name, 160, 13.5, 700)
    sl = wrap(sub, 170, 11.5) if sub else []
    w = max([tw(l, 13.5, 700) for l in lines] + [tw(l, 11.5) for l in sl] + [110]) + 36
    h = 30 + len(lines) * 17 + len(sl) * 15 + 16
    def draw(x, y):
        ry = 9
        o = (f'<path d="M{x:.1f},{y+ry:.1f} v{h-2*ry:.1f} a{w/2:.1f},{ry} 0 0 0 {w:.1f},0 v{-(h-2*ry):.1f}" '
             f'fill="{C["hdr"]}" stroke="{C["bd"]}" stroke-width="1.2"/>'
             f'<ellipse cx="{x+w/2:.1f}" cy="{y+ry:.1f}" rx="{w/2:.1f}" ry="{ry}" fill="{C["hdr"]}" stroke="{C["bd"]}" stroke-width="1.2"/>')
        o += mtext(x + w / 2, y + 2 * ry + 18, lines, 13.5, 700, C["accent"], "middle", 17)
        if sl:
            o += mtext(x + w / 2, y + 2 * ry + 18 + len(lines) * 17, sl, 11.5, 400, C["sub"], "middle", 15)
        return o
    return Node(id, w, h, draw)


def _element(e):
    k = e.get("kind", "box")
    if k == "component":
        return component_node(e["id"], e.get("name", e["id"]), e.get("stereotype", "component"), e.get("description"))
    if k == "interface":
        return interface_node(e["id"], e.get("name", e["id"]))
    if k == "datastore":
        return _datastore_node(e["id"], e.get("name", e["id"]), e.get("description"))
    if k == "actor":
        return actor_node(e["id"], e.get("name", e["id"]))
    if k == "node":
        return device_node(e["id"], e.get("name", e["id"]), e.get("stereotype", "device"), e.get("artifacts", []))
    return box_node(e["id"], e.get("name", e["id"]), e.get("description"))


_LINK = {"dependency": "dep", "requires": "dep", "provides": "assoc", "association": "assoc", "flow": "arrow",
         "uses": "arrow", "calls": "arrow", "data": "dashed", "realization": "realrev"}


def _grouped(spec, elements_key, groups_key, default_dir, ranksep=1.0, splines="ortho", stack=False):
    nodes, clusters = [], {}
    for i, g in enumerate(spec.get(groups_key, [])):
        mem = []
        for e in g.get("elements", []):
            nodes.append(_element(e))
            mem.append(e["id"])
        clusters[f"g{i}"] = (g.get("name", g.get("id", "")), mem)
    for e in spec.get(elements_key, []):
        nodes.append(_element(e))
    links = spec.get("links", [])
    _check_refs(spec.get("type", ""), {n.id for n in nodes}, [l["from"] for l in links] + [l["to"] for l in links])
    edges = []
    for l in links:
        k = _LINK.get(l.get("kind", "uses"), "arrow")
        if k == "realrev":
            edges.append(Edge(l["to"], l["from"], k))
        else:
            edges.append(Edge(l["from"], l["to"], k, l.get("label")))
    if stack:   # capas apiladas en orden: aristas invisibles de cada capa a la siguiente
        gs = [[e["id"] for e in g.get("elements", [])] for g in spec.get(groups_key, [])]
        for up, down in zip(gs, gs[1:]):
            for a_ in up:
                for b_ in down:
                    edges.append(Edge(a_, b_, "invis", weight=0))
    return layout(nodes, edges, clusters=clusters or None, rankdir=spec.get("direction", default_dir),
                  nodesep=0.7, ranksep=ranksep, splines=spec.get("splines", splines))


def component(spec):
    return _grouped(spec, "components", "groups", "LR", 1.1, "spline")


def architecture(spec):
    return _grouped(spec, "elements", "layers", "TB", 0.8, "spline", stack=True)


def deployment(spec):
    s = dict(spec)
    s["nodes_"] = [dict(n, kind=n.get("kind", "node")) for n in spec.get("nodes", [])]
    s["groups_"] = [dict(g, elements=[dict(e, kind=e.get("kind", "node")) for e in g.get("nodes", [])])
                    for g in spec.get("zones", [])]
    return _grouped(s, "nodes_", "groups_", "LR", 1.4, "spline")


BUILDERS = {
    "usecase": usecase, "activity": activity, "sequence": sequence, "class": classes,
    "conceptual": conceptual, "er": er, "roles": roles, "ibo": ibo, "state": state,
    "component": component, "architecture": architecture, "deployment": deployment,
}


def build(spec):
    t = spec.get("type")
    if t not in BUILDERS:
        raise SpecError(f"Tipo de diagrama desconocido: «{t}». Tipos válidos: {', '.join(BUILDERS)}")
    return BUILDERS[t](spec)
