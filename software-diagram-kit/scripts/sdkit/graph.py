"""Motor de diagramas de grafo: nodos medidos, layout con Graphviz (dot) y dibujo SVG propio.
Lo usan casos de uso, clases, modelo conceptual, DER, estados, componentes, arquitectura y despliegue."""
import json, subprocess, math, shutil
from .core import C, tw, text, mtext, wrap, arrow_head, actor_svg, E

S = 72.0   # px por pulgada de graphviz

# ───────────────────────── nodos
class Node:
    def __init__(self, id, w, h, draw, shape='box'):
        self.id, self.w, self.h, self.draw, self.shape = id, w, h, draw, shape

def class_node(id, name, attrs=(), methods=(), stereo=None, italic=False, style='class', badges=None, show_methods=True):
    """style: class | concept | table | enum"""
    fs = 13.5
    rows_a = list(attrs); rows_m = list(methods)
    hdr_h = 40 + (14 if stereo else 0)
    def rw(r):
        if style == 'table':
            nm, ty, bd = r
            return (30 if bd else 30) + tw(nm, fs, 600 if bd == 'PK' else 400) + tw(' : ' + ty, fs)
        return tw(r, fs)
    w = max([tw(name, 15, 700) + 40] + [rw(r) + 32 for r in rows_a] + [tw(m, fs) + 32 for m in rows_m] +
            ([tw('«' + stereo + '»', 11) + 30] if stereo else []))
    w = max(w, 170 if style != 'enum' else 150)
    rh = 22
    body_a = len(rows_a) * rh + (16 if rows_a else 8)
    body_m = (len(rows_m) * rh + 16) if (show_methods and style == 'class') else 0
    if style == 'class' and show_methods and not rows_m: body_m = 12
    h = hdr_h + body_a + body_m
    if style in ('concept', 'enum') and not rows_a: h = hdr_h + 6
    def draw(x, y):
        o = []
        if style == 'table':
            hb, ht, bd = C['tbl'], C['tblText'], C['tbl']
        elif style == 'enum':
            hb, ht, bd = C['grey'], C['ink'], C['bd']
        else:
            hb, ht, bd = C['hdr'], C['accent'], C['bd']
        o.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="12" fill="{C["bg"]}" stroke="{bd}" stroke-width="1"/>')
        o.append(f'<path d="M{x:.1f},{y+hdr_h:.1f} v-{hdr_h-12} a12,12 0 0 1 12,-12 h{w-24:.1f} a12,12 0 0 1 12,12 v{hdr_h-12} z" fill="{hb}"/>')
        o.append(f'<line x1="{x:.1f}" y1="{y+hdr_h:.1f}" x2="{x+w:.1f}" y2="{y+hdr_h:.1f}" stroke="{bd}" stroke-width="1"/>')
        ty = y + 25
        if stereo:
            o.append(text(x + w / 2, y + 17, '«' + stereo + '»', 11, 400, C['sub'] if style != 'table' else C['tblText'], 'middle'))
            ty += 12
        o.append(text(x + w / 2, ty, name, 15, 700, ht, 'middle', italic=italic))
        yy = y + hdr_h + 8 + 15
        for r in rows_a:
            if style == 'table':
                nm, typ, b = r
                if b:
                    bc = {'PK': (C['tbl'], C['tblText']), 'FK': (C['hdr'], C['accent']), 'UK': (C['grey'], C['ink']),
                          'PFK': (C['tbl'], C['tblText'])}[b]
                    lab = 'PK' if b == 'PFK' else b
                    o.append(f'<rect x="{x+14:.1f}" y="{yy-11:.1f}" width="22" height="14" rx="3" fill="{bc[0]}"/>')
                    o.append(text(x + 25, yy - 0.5, lab, 9.5, 700, bc[1], 'middle'))
                tx = x + 44
                o.append(f'<text x="{tx:.1f}" y="{yy:.1f}" font-size="{fs}" fill="{C["ink"]}"><tspan font-weight="{600 if b in ("PK","PFK") else 400}">{E(nm)}</tspan><tspan fill="{C["sub"]}"> : {E(typ)}</tspan></text>')
            else:
                o.append(text(x + 16, yy, r, fs, 400, C['ink']))
            yy += rh
        if style == 'class' and show_methods:
            my = y + hdr_h + body_a
            o.append(f'<line x1="{x:.1f}" y1="{my:.1f}" x2="{x+w:.1f}" y2="{my:.1f}" stroke="{bd}" stroke-width="1"/>')
            yy = my + 8 + 15
            for m in rows_m:
                o.append(text(x + 16, yy, m, fs, 400, C['ink'])); yy += rh
        return ''.join(o)
    return Node(id, w, h, draw)

def usecase_node(id, label):
    lines = wrap(label, 200, 13, 600)
    tw_ = max(tw(l, 13, 600) for l in lines)
    w = max(tw_ + 60, 170); h = max(len(lines) * 17 + 30, 56)
    def draw(x, y):
        return (f'<ellipse cx="{x+w/2:.1f}" cy="{y+h/2:.1f}" rx="{w/2:.1f}" ry="{h/2:.1f}" fill="{C["act"]}" stroke="{C["bd"]}" stroke-width="1.2"/>'
                + mtext(x + w / 2, y + h / 2 - (len(lines) - 1) * 8.5 + 4.5, lines, 13, 600, C['ink'], 'middle', 17))
    return Node(id, w, h, draw, 'ellipse')

def actor_node(id, label):
    lines = label.split('\n')
    w = max(max(tw(l, 13, 600) for l in lines) + 16, 60); h = 64 + len(lines) * 16
    def draw(x, y):
        return actor_svg(x + w / 2, y, label)
    return Node(id, w, h, draw)

def box_node(id, label, sub=None, fill=None, stroke=None, color=None, w=None):
    lines = wrap(label, 220, 14, 600)
    sl = wrap(sub, 220, 12) if sub else []
    ww = w or max([tw(l, 14, 600) for l in lines] + [tw(l, 12) for l in sl] + [120]) + 36
    h = len(lines) * 18 + len(sl) * 16 + 28
    def draw(x, y):
        o = f'<rect x="{x:.1f}" y="{y:.1f}" width="{ww:.1f}" height="{h:.1f}" rx="14" fill="{fill or C["act"]}" stroke="{stroke or C["bd"]}" stroke-width="1"/>'
        o += mtext(x + ww / 2, y + 22, lines, 14, 600, color or C['ink'], 'middle', 18)
        if sl: o += mtext(x + ww / 2, y + 22 + len(lines) * 18, sl, 12, 400, C['sub'], 'middle', 16)
        return o
    return Node(id, ww, h, draw)

def note_node(id, title, body, w=230):
    lines = wrap(body, w - 24, 12) if body else []
    h = 16 + (16 if title else 0) + len(lines) * 16 + 8
    def draw(x, y):
        f = 12
        o = (f'<path d="M{x},{y} h{w-f} l{f},{f} v{h-f} h-{w} z" fill="{C["noteBg"]}"/>'
             f'<path d="M{x+w-f},{y} v{f} h{f} z" fill="{C["noteFold"]}"/>')
        yy = y + 20
        if title: o += text(x + 12, yy, title, 12, 600, C['noteTx']); yy += 16
        o += mtext(x + 12, yy, lines, 12, 400, C['noteTx'], 'start', 16)
        return o
    return Node(id, w, h, draw)

def rule_node(id, title, body, w=300):
    lines = wrap(body, w - 24, 12)
    h = 20 + 16 + len(lines) * 16 + 6
    def draw(x, y):
        return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="{C["bg"]}" stroke="{C["dash"]}" stroke-dasharray="4 3"/>'
                + text(x + 12, y + 22, title, 12, 600, C['ink']) + mtext(x + 12, y + 40, lines, 12, 400, C['sub'], 'start', 16))
    return Node(id, w, h, draw)

# ───────────────────────── edges
class Edge:
    def __init__(self, a, b, kind='assoc', label=None, ta=None, hb=None, weight=1, constraint=True, minlen=1):
        self.a, self.b, self.kind, self.label, self.ta, self.hb = a, b, kind, label, ta, hb
        self.weight, self.constraint, self.minlen = weight, constraint, minlen

def _simplify(pts):
    out = []
    for p in pts:
        if out and abs(out[-1][0] - p[0]) < .5 and abs(out[-1][1] - p[1]) < .5: continue
        out.append(p)
    res = [out[0]]
    for k in range(1, len(out) - 1):
        a, b, c = res[-1], out[k], out[k + 1]
        if abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])) < 1.0: continue
        res.append(b)
    res.append(out[-1])
    return res

def layout(nodes, edges, clusters=None, rankdir='TB', nodesep=0.7, ranksep=0.9, splines='ortho', extra='', same_rank=None, cluster_style=None, lane_order=None, route=None, pack=None, pack_w=2200, pack_k=4, newrank=True, rank_min=None, rank_max=None):
    """clusters: dict nombre -> (titulo, [ids]). Devuelve svg, W, H."""
    nd = {n.id: n for n in nodes}
    def q(s): return '"' + s.replace('"', '\\"') + '"'
    L = [f'digraph G {{ graph[rankdir={rankdir}, splines={splines}, nodesep={nodesep}, ranksep={ranksep}, {'newrank=true, ' if newrank else ''}pad=0.2 {extra}];',
         'node[shape=box, fixedsize=true, label=""]; edge[dir=none, arrowhead=none];']
    inclu = set()
    for ci, (cname, (ctitle, ids)) in enumerate((clusters or {}).items()):
        L.append(f'subgraph cluster_{ci} {{ label=" "; margin=26; ')
        for i in ids:
            n = nd[i]; inclu.add(i)
            L.append(f'{q(i)}[width={n.w/S:.3f}, height={(n.h + 0)/S:.3f}];')
        L.append('}')
    for n in nodes:
        if n.id not in inclu:
            L.append(f'{q(n.id)}[width={n.w/S:.3f}, height={n.h/S:.3f}];')
    if pack:
        ndict = {n.id: n for n in nodes}
        if rankdir in ('TB', 'BT'):
            rows, cur, w = [], [], 0
            for i in pack:
                if cur and w + ndict[i].w > pack_w: rows.append(cur); cur, w = [], 0
                cur.append(i); w += ndict[i].w + 40
            if cur: rows.append(cur)
            for r in range(1, len(rows)):
                for i in rows[r]:
                    a_, b_ = (rows[r-1][0], i) if rankdir == 'TB' else (i, rows[r-1][0])
                    L.append(f'{q(a_)} -> {q(b_)} [style=invis, weight=0];')
        else:
            for s in range(0, len(pack), pack_k):
                grp = pack[s:s + pack_k]
                for a_, b_ in zip(grp, grp[1:]): L.append(f'{q(a_)} -> {q(b_)} [style=invis, weight=0];')
    if lane_order and len(lane_order) > 1:
        # cadena invisible en el mismo rango para fijar el orden izquierda→derecha de los carriles
        for a_, b_ in zip(lane_order, lane_order[1:]):
            L.append(f'{q(a_)} -> {q(b_)} [style=invis, constraint=false, weight=0];')
    if rank_min: L.append('{rank=min; ' + ' '.join(q(i) for i in rank_min) + '}')
    if rank_max: L.append('{rank=max; ' + ' '.join(q(i) for i in rank_max) + '}')
    for grp in (same_rank or []):
        L.append('{rank=same; ' + ' '.join(q(i) for i in grp) + '}')
    for e in edges:
        attrs = [f'weight={e.weight}', f'minlen={e.minlen}']
        if not e.constraint: attrs.append('constraint=false')
        if e.kind == 'invis': attrs.append('style=invis')
        if e.label and splines != 'ortho': attrs.append('label=' + q(e.label).replace(chr(10), '\\n') + ', fontsize=13, fontname="Helvetica"')
        L.append(f'{q(e.a)} -> {q(e.b)} [{", ".join(attrs)}];')
    L.append('}')
    dot = '\n'.join(L)
    if not shutil.which('dot'):
        raise RuntimeError('Falta Graphviz: instalalo (https://graphviz.org/download/) y verificá que el comando "dot" esté en el PATH.')
    r = subprocess.run(['dot', '-Tjson'], input=dot, capture_output=True, text=True)
    k_ = 0
    while r.returncode and k_ < 8:     # el modo ortho de algunas versiones de graphviz falla a veces con clusters: variar la separación
        k_ += 1
        dot2 = dot.replace(f'nodesep={nodesep}', f'nodesep={nodesep + 0.07 * k_:.2f}').replace(f'ranksep={ranksep}', f'ranksep={ranksep + 0.05 * k_:.2f}')
        r = subprocess.run(['dot', '-Tjson'], input=dot2, capture_output=True, text=True)
    if r.returncode:
        r = subprocess.run(['dot', '-Tjson'], input=dot.replace('splines=ortho', 'splines=polyline'), capture_output=True, text=True)
        splines = 'polyline'
    if r.returncode: raise RuntimeError(r.stderr + dot)
    d = json.loads(r.stdout)
    bb = [float(v) for v in d['bb'].split(',')]
    H = bb[3]; W = bb[2]
    pos = {}; cl_boxes = []
    names = list((clusters or {}).items())
    for o in d['objects']:
        if 'nodes' in o or o.get('name', '').startswith('cluster_'):
            if o.get('bb'):
                b = [float(v) for v in o['bb'].split(',')]
                ci = int(o['name'].split('_')[1])
                cl_boxes.append((b[0], H - b[3], b[2] - b[0], b[3] - b[1], names[ci][1][0]))
            continue
        if 'pos' in o:
            x, y = map(float, o['pos'].split(','))
            n = nd[o['name']]
            pos[n.id] = (x - n.w / 2, H - y - n.h / 2)
    gid = {o['_gvid']: o['name'] for o in d['objects']}
    svg = []
    # clusters
    cs = (cluster_style or {})
    if cs.get('lanes') and cl_boxes:
        order_ = {t: i for i, (t, _) in enumerate([v for v in (clusters or {}).values()])}
        cl_boxes.sort(key=lambda b: b[0])
        HB = 44
        xs = [b[0] for b in cl_boxes] + [cl_boxes[-1][0] + cl_boxes[-1][2]]
        # bordes de carril: puntos medios entre clusters vecinos
        edges_x = [0] + [((cl_boxes[i][0] + cl_boxes[i][2]) + cl_boxes[i+1][0]) / 2 for i in range(len(cl_boxes) - 1)] + [W]
        lane = []
        for i, b in enumerate(cl_boxes):
            x0, x1 = edges_x[i], edges_x[i + 1]
            fill = C['alt'] if i % 2 else '#FFFFFF'
            lane.append(f'<rect x="{x0:.1f}" y="{-HB}" width="{x1-x0:.1f}" height="{H+HB:.1f}" fill="{fill}" stroke="{C["lane"]}" stroke-width="1.2"/>')
            lane.append(f'<rect x="{x0:.1f}" y="{-HB}" width="{x1-x0:.1f}" height="{HB}" fill="{C["act"]}" stroke="{C["lane"]}" stroke-width="1.2"/>')
            lane.append(text((x0 + x1) / 2, -HB + 27, b[4].upper(), 13, 700, C['accent'], 'middle', ls='0.6'))
        svg.append('<g>' + ''.join(lane) + '</g>')
        cl_boxes = []
        svg.insert(0, f'<g transform="translate(0,{HB})">'); _lanes_shift = HB
    else:
        _lanes_shift = 0
    for (x, y, w, h, title) in cl_boxes:
        svg.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="10" fill="{cs.get("fill", "#FFFFFF")}" stroke="{cs.get("stroke", C["lane"])}" stroke-width="1.2"/>')
        svg.append(text(x + 16, y + 22, title.upper(), 12.5, 700, C['accent'], 'start', ls='0.6'))
    # edges
    elabels = []
    pool = {}
    for e in edges: pool.setdefault((e.a, e.b), []).append(e)
    for k, ed in enumerate(d.get('edges', [])):
        key = (gid[ed['tail']], gid[ed['head']])
        lst_ = pool.get(key)
        if not lst_: continue
        e = lst_.pop(0)
        if e.kind == 'invis': continue
        if route:
            pts = route(e, pos, nd)
            if not pts: continue
            svg.append(_edge_svg(e, pts, 'ortho')); elabels.append((e, pts)); continue
        pts = []
        for op in ed.get('_draw_', []):
            if op['op'] in ('b', 'B', 'L', 'p'): pts += op['points']
        if not pts: continue
        pts = [(p[0], H - p[1]) for p in pts]
        if 'lp' in ed:
            lx, ly = map(float, ed['lp'].split(',')); e._lp = (lx, H - ly)
        pts = _simplify(pts) if splines == 'ortho' else pts
        svg.append(_edge_svg(e, pts, splines))
        elabels.append((e, pts))
    for n in nodes:
        x, y = pos[n.id]; svg.append(n.draw(x, y))
    for e, pts in elabels:
        svg.append(_edge_labels(e, pts, 'ortho' if route else splines))
    if _lanes_shift:
        svg.append('</g>'); H += _lanes_shift
    return ''.join(svg), W, H

def _edge_svg(e, pts, splines):
    dash = ' stroke-dasharray="6 5"' if e.kind in ('dep', 'real', 'realrev', 'include', 'extend', 'dashed') else ''
    col = C['line']
    if splines == 'ortho' or splines == 'line' or splines == 'polyline':
        d = 'M' + ' L'.join(f'{x:.1f},{y:.1f}' for x, y in pts)
    else:
        d = f'M{pts[0][0]:.1f},{pts[0][1]:.1f} ' + ' '.join(
            f'C{pts[i][0]:.1f},{pts[i][1]:.1f} {pts[i+1][0]:.1f},{pts[i+1][1]:.1f} {pts[i+2][0]:.1f},{pts[i+2][1]:.1f}'
            for i in range(1, len(pts) - 2, 3))
    if e.kind == 'note':
        o = f'<path d="{d}" fill="none" stroke="{C["noteLn"]}" stroke-width="1.6" stroke-dasharray="6 5"/>'
        ex, ey = pts[-1]; px, py = pts[-2]
        return o + arrow_head(ex, ey, ex - px, ey - py, 'fill', C['noteLn'], 7)
    if e.kind == 'flow': col = C['flow']
    o = f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{2 if e.kind == "flow" else 1.75}" stroke-linejoin="round"{dash}/>'
    if e.kind in ('genrev', 'realrev'): pts = pts[::-1]
    ex, ey = pts[-1]; px, py = pts[-2]
    sx, sy = pts[0]; qx, qy = pts[1]
    if e.kind in ('gen', 'real', 'genrev', 'realrev'): o += arrow_head(ex, ey, ex - px, ey - py, 'tri')
    elif e.kind == 'flow': o += arrow_head(ex, ey, ex - px, ey - py, 'fill', C['flow'], 9)
    elif e.kind in ('dep', 'include', 'extend', 'arrow', 'nav'): o += arrow_head(ex, ey, ex - px, ey - py, 'open')
    elif e.kind == 'agg': o += arrow_head(sx, sy, sx - qx, sy - qy, 'diamond')
    elif e.kind == 'comp': o += arrow_head(sx, sy, sx - qx, sy - qy, 'fdiamond')
    elif e.kind in ('trans', 'msg'): o += arrow_head(ex, ey, ex - px, ey - py, 'fill', C['line'], 9)
    return o

def _edge_labels(e, pts, splines):
    o = []
    def near(p, q, lab, side):
        # etiqueta de multiplicidad cerca de p, sobre el segmento p->q
        dx, dy = q[0] - p[0], q[1] - p[1]; L = math.hypot(dx, dy) or 1; ux, uy = dx / L, dy / L
        bx, by = p[0] + ux * 16, p[1] + uy * 16
        if abs(ux) > abs(uy):   # horizontal
            return text(bx + (4 if ux > 0 else -4), by - 7, lab, 13, 700, C['accent'], 'start' if ux > 0 else 'end')
        return text(bx + 8, by + (10 if uy > 0 else -2), lab, 13, 700, C['accent'], 'start')
    if e.label and e.kind == 'flow':
        p, q_ = pts[0], pts[1]
        if abs(p[1] - q_[1]) < 1:   # sale horizontal
            dx = 1 if q_[0] > p[0] else -1
            o.append(text(p[0] + dx * 10, p[1] - 8, e.label, 12, 400, C['sub'], 'start' if dx > 0 else 'end'))
        else:
            o.append(text(p[0] + 8, p[1] + 18, e.label, 12, 400, C['sub'], 'start'))
        return ''.join(o)
    if e.label and e.kind == 'note':
        return ''
    if e.label:
        # segmento más largo
        if splines == 'ortho':
            best = max(range(len(pts) - 1), key=lambda i: math.hypot(pts[i+1][0]-pts[i][0], pts[i+1][1]-pts[i][1]))
            a, b = pts[best], pts[best + 1]
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        elif getattr(e, '_lp', None):
            mx, my = e._lp; a, b = (0, 0), (0, 1)
        else:
            nseg = (len(pts) - 1) // 3; k = nseg // 2
            p0, p1, p2, p3 = pts[3*k], pts[3*k+1], pts[3*k+2], pts[3*k+3]
            t = 0.5 if nseg % 2 else 0.0
            if nseg % 2 == 0 and k > 0: mx, my = p0
            else:
                mx = (1-t)**3*p0[0] + 3*(1-t)**2*t*p1[0] + 3*(1-t)*t*t*p2[0] + t**3*p3[0]
                my = (1-t)**3*p0[1] + 3*(1-t)**2*t*p1[1] + 3*(1-t)*t*t*p2[1] + t**3*p3[1]
            a, b = (0, 0), (0, 1)
        lab = e.label
        w = tw(lab.replace('\n', ' '), 12.5) + 10
        if '\n' in lab:
            ls_ = lab.split('\n'); w = max(tw(l, 12.5) for l in ls_) + 12; hh = len(ls_) * 16 + 6
            o.append(f'<rect x="{mx-w/2:.1f}" y="{my-hh/2:.1f}" width="{w:.1f}" height="{hh}" rx="4" fill="{C["bg"]}" opacity="0.95"/>')
            o.append(mtext(mx, my - hh / 2 + 15, ls_, 12.5, 400, C['sub'], 'middle', 16, italic=True))
        elif abs(a[1] - b[1]) < 1:   # horizontal: verbo debajo de la línea (las multiplicidades van arriba)
            o.append(f'<rect x="{mx-w/2:.1f}" y="{my+3:.1f}" width="{w:.1f}" height="16" fill="{C["bg"]}" opacity="0.9"/>')
            o.append(text(mx, my + 15, lab, 12.5, 400, C['sub'], 'middle', italic=True))
        else:
            o.append(f'<rect x="{mx-w/2:.1f}" y="{my-9:.1f}" width="{w:.1f}" height="17" fill="{C["bg"]}" opacity="0.92"/>')
            o.append(text(mx, my + 4, lab, 12.5, 400, C['sub'], 'middle', italic=True))
    if e.ta: o.append(near(pts[0], pts[1], e.ta, 0))
    if e.hb: o.append(near(pts[-1], pts[-2], e.hb, 1))
    return ''.join(o)

# ───────────────────────── actividad
def action_node(id, label, sub=None):
    return box_node(id, label, sub)

def diamond_node(id, label):
    lines = wrap(label, 130, 12.5, 600)
    w = max(max(tw(l, 12.5, 600) for l in lines) * 1.55 + 40, 150); h = max(len(lines) * 16 * 1.7 + 30, 84)
    def draw(x, y):
        cx, cy = x + w / 2, y + h / 2
        return (f'<path d="M{cx},{y} L{x+w},{cy} L{cx},{y+h} L{x},{cy} Z" fill="{C["hdr"]}" stroke="{C["hdr"]}" stroke-width="1"/>'
                + mtext(cx, cy - (len(lines) - 1) * 8 + 4.5, lines, 12.5, 600, C['ink'], 'middle', 16))
    return Node(id, w, h, draw, 'diamond')

def start_node(id):
    def draw(x, y): return f'<circle cx="{x+14}" cy="{y+14}" r="12" fill="{C["ink"]}"/>'
    return Node(id, 28, 28, draw, 'circle')

def end_node(id, label=None):
    def draw(x, y):
        o = f'<circle cx="{x+14}" cy="{y+14}" r="12" fill="{C["bg"]}" stroke="{C["ink"]}" stroke-width="2"/><circle cx="{x+14}" cy="{y+14}" r="7" fill="{C["ink"]}"/>'
        if label: o += text(x + 14, y + 46, label, 12, 400, C['sub'], 'middle')
        return o
    return Node(id, 28, 28, draw, 'circle')

def role_node(id, name, desc):
    sub = wrap(desc, 260, 11.5)
    w = max([tw(name, 13.5, 700) + 20] + [tw(l, 11.5) + 20 for l in sub] + [120])
    h = 64 + 18 + len(sub) * 15 + 6
    def draw(x, y):
        cx = x + w / 2
        s = actor_svg(cx, y, '')
        s += text(cx, y + 74, name, 13.5, 700, C['ink'], 'middle')
        s += mtext(cx, y + 92, sub, 11.5, 400, C['sub'], 'middle', 15)
        return s
    return Node(id, w, h, draw)


# ───────────────────────── estados, componentes, despliegue
def state_node(id, name, entry=None, do=None, exit=None):
    """Estado UML: caja redondeada con nombre y, opcionalmente, acciones entry/do/exit."""
    acts = [f'entry / {entry}' if entry else None, f'do / {do}' if do else None, f'exit / {exit}' if exit else None]
    acts = [a for a in acts if a]
    al = []
    for a in acts: al += wrap(a, 240, 12)
    w = max([tw(name, 14, 700) + 44] + [tw(l, 12) + 30 for l in al] + [130])
    h = 44 + (len(al) * 16 + 12 if al else 0)
    def draw(x, y):
        o = f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="22" fill="{C["act"]}" stroke="{C["bd"]}" stroke-width="1.2"/>'
        o += text(x + w / 2, y + 27, name, 14, 700, C['accent'], 'middle')
        if al:
            o += f'<line x1="{x:.1f}" y1="{y+42:.1f}" x2="{x+w:.1f}" y2="{y+42:.1f}" stroke="{C["bd"]}"/>'
            o += mtext(x + 16, y + 60, al, 12, 400, C['sub'], 'start', 16)
        return o
    return Node(id, w, h, draw)


def component_node(id, name, stereo='component', sub=None):
    """Componente UML: caja con estereotipo e ícono de componente en la esquina."""
    lines = wrap(name, 220, 14, 700)
    sl = wrap(sub, 220, 12) if sub else []
    w = max([tw(l, 14, 700) for l in lines] + [tw(l, 12) for l in sl] + [tw('«' + stereo + '»', 11) if stereo else 0, 120]) + 64
    h = 30 + (14 if stereo else 0) + len(lines) * 18 + len(sl) * 16
    def draw(x, y):
        o = f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="10" fill="{C["act"]}" stroke="{C["bd"]}" stroke-width="1.2"/>'
        ix, iy = x + w - 30, y + 10
        o += (f'<rect x="{ix+4}" y="{iy}" width="16" height="20" rx="2" fill="{C["bg"]}" stroke="{C["accent"]}" stroke-width="1.2"/>'
              f'<rect x="{ix}" y="{iy+4}" width="9" height="4" fill="{C["bg"]}" stroke="{C["accent"]}" stroke-width="1.2"/>'
              f'<rect x="{ix}" y="{iy+12}" width="9" height="4" fill="{C["bg"]}" stroke="{C["accent"]}" stroke-width="1.2"/>')
        yy = y + 22
        if stereo:
            o += text(x + (w - 24) / 2, yy - 2, '«' + stereo + '»', 11, 400, C['sub'], 'middle'); yy += 14
        o += mtext(x + (w - 24) / 2, yy + 4, lines, 14, 700, C['accent'], 'middle', 18)
        if sl: o += mtext(x + (w - 24) / 2, yy + 4 + len(lines) * 18, sl, 12, 400, C['sub'], 'middle', 16)
        return o
    return Node(id, w, h, draw)


def interface_node(id, name):
    """Interfaz provista (notación «lollipop»): círculo con el nombre debajo."""
    w = max(tw(name, 12, 600) + 16, 40); h = 44
    def draw(x, y):
        cx = x + w / 2
        return (f'<circle cx="{cx:.1f}" cy="{y+11:.1f}" r="10" fill="{C["bg"]}" stroke="{C["accent"]}" stroke-width="1.6"/>'
                + text(cx, y + 38, name, 12, 600, C['ink'], 'middle'))
    return Node(id, w, h, draw)


def device_node(id, name, stereo='device', artifacts=()):
    """Nodo de despliegue: cubo 3D con estereotipo y los artefactos que aloja."""
    D = 12
    lines = wrap(name, 240, 14, 700)
    arts = [wrap(a, 220, 12, 600) for a in artifacts]
    aw = [max(tw(l, 12, 600) for l in a) for a in arts] or [0]
    w = max([tw(l, 14, 700) + 36 for l in lines] + [tw('«' + stereo + '»', 11) + 36] + [a + 76 + 30 + D for a in aw] + [186])
    ah = sum(len(a) * 16 + 14 for a in arts) + (len(arts) * 6)
    h = 24 + 14 + len(lines) * 18 + (ah + 14 if arts else 8) + D
    def draw(x, y):
        y2 = y + D
        o = (f'<path d="M{x:.1f},{y2:.1f} l{D},{-D} h{w-D:.1f} v{h-D:.1f} l{-D},{D} z" fill="{C["hdr"]}" stroke="{C["bd"]}" stroke-width="1.2"/>'
             f'<rect x="{x:.1f}" y="{y2:.1f}" width="{w-D:.1f}" height="{h-D:.1f}" fill="{C["act"]}" stroke="{C["bd"]}" stroke-width="1.2"/>'
             f'<path d="M{x+w-D:.1f},{y2:.1f} l{D},{-D}" stroke="{C["bd"]}" stroke-width="1.2"/>')
        cx = x + (w - D) / 2
        o += text(cx, y2 + 20, '«' + stereo + '»', 11, 400, C['sub'], 'middle')
        o += mtext(cx, y2 + 38, lines, 14, 700, C['accent'], 'middle', 18)
        yy = y2 + 38 + len(lines) * 18 - 4
        for a in arts:
            bh = len(a) * 16 + 14
            o += f'<rect x="{x+14:.1f}" y="{yy:.1f}" width="{w-D-28:.1f}" height="{bh}" rx="6" fill="{C["bg"]}" stroke="{C["bd"]}"/>'
            o += text(x + 26, yy + 18, '«artifact»', 9.5, 400, C['sub'])
            o += mtext(x + 86, yy + 18, a, 12, 600, C['ink'], 'start', 16)
            yy += bh + 6
        return o
    return Node(id, w, h, draw)


def choice_node(id):
    """Pseudoestado de decisión (rombo chico) para diagramas de estados."""
    def draw(x, y):
        return f'<path d="M{x+14},{y} L{x+28},{y+14} L{x+14},{y+28} L{x},{y+14} Z" fill="{C["hdr"]}" stroke="{C["accent"]}" stroke-width="1.2"/>'
    return Node(id, 28, 28, draw, 'diamond')
