"""Diagramas de actividad con carriles: ubicación en grilla y ruteo ortogonal propio.

Cada nodo indica su carril y, opcionalmente, su fila. Si falta la fila se asigna sola
recorriendo los flujos desde el nodo inicial (orden topológico por niveles)."""
from .graph import action_node, diamond_node, start_node, end_node, note_node, _edge_svg, _edge_labels, Edge
from .core import C, text

GAP = 46     # separación vertical entre filas
HB = 44      # alto del encabezado de carril

def build(d):
    lanes = d['lanes']; LW = d.get('widths') or [420] * len(lanes)
    x0 = []; acc = 0
    for w in LW: x0.append(acc); acc += w
    W = acc
    N = {}; place = {}
    for spec in d['nodes']:
        t, i, ln, row = spec[:4]; rest = spec[4:]
        lab = rest[0] if len(rest) > 0 else None; sub = rest[1] if len(rest) > 1 else None
        dx = rest[2] if len(rest) > 2 else 0
        if t == 'a': n = action_node(i, lab, sub)
        elif t == 'd': n = diamond_node(i, lab)
        elif t == 's': n = start_node(i)
        elif t == 'e': n = end_node(i, lab)
        elif t == 'n': n = note_node(i, lab, sub, 210)
        N[i] = n; place[i] = (lanes.index(ln), row, dx)
    rows = sorted({p[1] for p in place.values()})
    rh = {r: max(N[i].h for i in N if place[i][1] == r) for r in rows}
    ry = {}; y = 34
    for r in range(min(rows), max(rows) + 1):
        if r in rh: ry[r] = y; y += rh[r] + GAP
        else: ry[r] = y; y += 20
    H = y + 10
    pos = {}
    for i, n in N.items():
        li, r, dx = place[i]
        cx = x0[li] + LW[li] / 2 + dx
        pos[i] = (cx - n.w / 2, ry[r] + (rh[r] - n.h) / 2)
    def box(i):
        x, y_ = pos[i]; return x, y_, N[i].w, N[i].h
    def cxy(i):
        x, y_, w, h = box(i); return x + w / 2, y_ + h / 2
    svg = []
    # carriles
    for k, l in enumerate(lanes):
        fill = C['alt'] if k % 2 else '#FFFFFF'
        svg.append(f'<rect x="{x0[k]}" y="{-HB}" width="{LW[k]}" height="{H+HB}" fill="{fill}" stroke="{C["lane"]}" stroke-width="1.2"/>')
        svg.append(f'<rect x="{x0[k]}" y="{-HB}" width="{LW[k]}" height="{HB}" fill="{C["act"]}" stroke="{C["lane"]}" stroke-width="1.2"/>')
        svg.append(text(x0[k] + LW[k] / 2, -HB + 27, l.upper(), 13, 700, C['accent'], 'middle', ls='0.6'))
    def side(i, s):
        x, y_, w, h = box(i); cx, cy = x + w / 2, y_ + h / 2
        return {'t': (cx, y_), 'b': (cx, y_ + h), 'l': (x, cy), 'r': (x + w, cy)}[s]
    def route(a, b, ports, X=None):
        ax, ay, aw, ah = box(a); bx, by, bw, bh = box(b)
        acx, acy = cxy(a); bcx, bcy = cxy(b)
        if ports is None:
            if by >= ay + ah - 1: ports = 'bt'
            elif abs(acy - bcy) < 2: ports = 'rl' if bcx > acx else 'lr'
            else: ports = 'rr'
        o, i_ = ports[0], ports[1]
        p = side(a, o); q = side(b, i_)
        if o == 'b' and i_ == 't':
            if abs(p[0] - q[0]) < 1.5: return [p, (p[0], q[1])]
            my = q[1] - 22 if X is None else (p[1] + 16 if X == 'QSEL' else X)
            return [p, (p[0], my), (q[0], my), q]
        if o in 'lr' and i_ == 't':
            return [p, (q[0], p[1]), q]
        if o == 'b' and i_ in 'lr':
            return [p, (p[0], q[1]), q]
        if o in 'lr' and i_ in 'lr' and o != i_:
            if abs(p[1] - q[1]) < 1.5: return [p, q]
            mx = (p[0] + q[0]) / 2 if X is None else X
            return [p, (mx, p[1]), (mx, q[1]), q]
        # mismo lado: bucle por fuera
        y0, y1 = min(ay, by), max(ay + ah, by + bh)
        near = [box(k) for k in N if box(k)[1] < y1 and box(k)[1] + box(k)[3] > y0]
        if o == 'r':
            XX = X if X is not None else max(bb[0] + bb[2] for bb in near) + 24
        else:
            XX = X if X is not None else min(bb[0] for bb in near) - 24
        return [p, (XX, p[1]), (XX, q[1]), q]
    edges = []
    for f in d['flows']:
        a, b = f[0], f[1]; g = f[2] if len(f) > 2 else None
        ports = f[3] if len(f) > 3 else None; X = f[4] if len(f) > 4 else None
        e = Edge(a, b, 'note' if N[b].shape == 'box' and b.startswith('n_') else 'flow', g)
        pts = route(a, b, ports, X)
        edges.append((e, pts))
    for e, pts in edges: svg.append(_edge_svg(e, pts, 'ortho'))
    for i, n in N.items(): svg.append(n.draw(*pos[i]))
    for e, pts in edges: svg.append(_edge_labels(e, pts, 'ortho'))
    return f'<g transform="translate(0,{HB})">' + ''.join(svg) + '</g>', W, H + HB
