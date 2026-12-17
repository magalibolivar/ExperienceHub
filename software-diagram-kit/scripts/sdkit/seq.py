"""Diagramas de secuencia: parser (subconjunto de PlantUML y Mermaid) + layout + SVG."""
import re
from .core import C, tw, text, mtext, wrap, arrow_head, actor_svg, E

MSG_W = 300          # ancho máximo de texto de un mensaje antes de partirlo
FS = 12.5

def _clean(s):
    s = re.sub(r"\s+'.*$", '', s)            # comentario PlantUML al final
    return s.rstrip()

def parse(src):
    lines = src.replace('\r', '').split('\n')
    parts, order = {}, []
    items = []        # árbol: lista de nodos
    stack = [items]
    title = None
    i = 0
    last = [None]
    def add_part(kind, label, alias):
        label = label.replace('\\n', '\n').replace('<br/>', '\n').strip('"')
        if alias not in parts:
            parts[alias] = dict(kind=kind, label=label); order.append(alias)
        else:
            parts[alias]['label'] = label; parts[alias]['kind'] = kind
    def ensure(a):
        if a not in parts: add_part('participant', a, a)
    while i < len(lines):
        raw = lines[i]; l = _clean(raw.strip()); i += 1
        if not l or l.startswith("'") or l.startswith('skinparam') or l.startswith('@') or l.startswith('hide') \
           or l.startswith('sequenceDiagram') or l.startswith('autonumber') or l.startswith('activate') \
           or l.startswith('deactivate') or l.startswith('---') or l.startswith('config:') or l.startswith('|||') \
           or l.startswith('...') or l.startswith('}') or l.startswith('box ') or l == 'end box':
            continue
        if re.match(r'^(sequence|messageMargin|messageFontSize|actorFontSize|noteFontSize|actorMargin|width|boxMargin|useMaxWidth|wrap|mirrorActors|showSequenceNumbers):', l):
            continue
        m = re.match(r'^title:?\s*(.*)$', l)
        if m: title = m.group(1).strip(); continue
        m = re.match(r'^(actor|participant|database|boundary|control|entity|collections|queue)\s+(".*?"|\S+)(?:\s+as\s+(\S+))?', l)
        if m:
            kind, lab, al = m.group(1), m.group(2), m.group(3)
            if kind in ('boundary', 'control', 'entity', 'collections', 'queue'): kind = 'participant'
            # mermaid: participant BD@{ "type": "database" }
            if '@{' in l:
                al = lab.split('@')[0]; lab = al; kind = 'database'
            if al is None: al = lab.strip('"')
            # mermaid "participant X as :Label"
            mm = re.match(r'^(actor|participant)\s+(\S+)\s+as\s+(.+)$', l)
            if mm and not lab.startswith('"'):
                al, lab = mm.group(2), mm.group(3)
            add_part(kind, lab, al); continue
        m = re.match(r'^(alt|opt|loop|group|critical|break|par)\b\s*(.*)$', l)
        if m:
            node = dict(t='frag', kind=m.group(1), sections=[dict(guard=m.group(2).strip(), body=[])])
            stack[-1].append(node); stack.append(node['sections'][-1]['body']); continue
        m = re.match(r'^(else|and)\b\s*(.*)$', l)
        if m:
            stack.pop()
            frag = None
            # buscar el fragmento abierto
            parent = stack[-1]
            frag = parent[-1]
            frag['sections'].append(dict(guard=m.group(2).strip(), body=[]))
            stack.append(frag['sections'][-1]['body']); continue
        if l == 'end':
            stack.pop(); continue
        m = re.match(r'^==\s*(.*?)\s*==$', l)
        if m: stack[-1].append(dict(t='sep', text=m.group(1))); continue
        # ref over A, B : texto   |  ref over A ... end ref
        m = re.match(r'^ref over\s+([^:]+?)(?:\s*:\s*(.*))?$', l)
        if m:
            who = [w.strip() for w in m.group(1).split(',')]
            if m.group(2): txt = m.group(2)
            else:
                buf = []
                while i < len(lines) and not lines[i].strip().startswith('end ref'):
                    buf.append(lines[i].strip()); i += 1
                i += 1; txt = '\n'.join(buf)
            for w in who: ensure(w)
            stack[-1].append(dict(t='ref', who=who, text=txt)); continue
        # notas
        m = re.match(r'^note\s+(right|left|over)(?:\s+of)?\s*([^:]*?)\s*(?::\s*(.*))?$', l, re.I)
        if m:
            pos, who, txt = m.group(1).lower(), m.group(2).strip(), m.group(3)
            if txt is None:
                buf = []
                while i < len(lines) and not re.match(r'^\s*end\s*note', lines[i]):
                    buf.append(lines[i].strip()); i += 1
                i += 1; txt = '\n'.join(buf)
            txt = txt.replace('<br/>', '\n').replace('\\n', '\n')
            who = [w.strip() for w in who.split(',') if w.strip()]
            if not who and last[0]: who = [last[0]]
            stack[-1].append(dict(t='note', pos=pos, who=who, text=txt)); continue
        # mensajes  A -> B : txt   /  A ->> B: txt  / A-->>B: txt
        m = re.match(r'^([\w.]+|"[^"]+")\s*(-->>|->>|-->|->|<--|<-|-x|--x)\s*([\w.]+|"[^"]+")\s*(?::\s*(.*))?$', l)
        if m:
            a, arr, b, txt = m.group(1).strip('"'), m.group(2), m.group(3).strip('"'), (m.group(4) or '')
            if arr.startswith('<'):
                a, b = b, a; arr = arr[1:] + '>' if False else ('--' if arr == '<--' else '->')
            ensure(a); ensure(b)
            ret = arr.startswith('--')
            txt = txt.replace('<br/>', '\n').replace('\\n', '\n')
            stack[-1].append(dict(t='msg', a=a, b=b, ret=ret, text=txt)); last[0] = b if not ret else a
            if a == b: last[0] = a
            continue
        # otras líneas: ignorar
    return dict(title=title, parts=parts, order=order, items=items)


def layout_and_draw(model):
    parts, order = model['parts'], model['order']
    idx = {a: k for k, a in enumerate(order)}
    n = len(order)
    # tamaño de cabeceras
    PW = []
    for a in order:
        p = parts[a]; lines = p['label'].split('\n')
        w = max(tw(l, 13.5, 600) for l in lines) + 28
        if p['kind'] == 'actor': w = max(w - 10, 90)
        PW.append(max(w, 96))
        p['lines'] = lines
    HEAD_H = max((len(parts[a]['lines']) * 17 + 22) if parts[a]['kind'] == 'participant' else
                 (64 + len(parts[a]['lines']) * 16 if parts[a]['kind'] == 'actor' else 70) for a in order)
    # restricciones horizontales
    gaps = [0.0] * max(n - 1, 0)
    for k in range(n - 1): gaps[k] = PW[k] / 2 + PW[k + 1] / 2 + 26
    spans = []          # (i, j, need)
    def walk(items):
        for it in items:
            if it['t'] == 'msg':
                i, j = idx[it['a']], idx[it['b']]
                lines = wrap(it['text'], MSG_W, FS)
                it['lines'] = lines
                w = max([tw(l, FS) for l in lines] + [0])
                if i == j:
                    if i < n - 1: spans.append((i, i + 1, w + 52))
                else:
                    lo, hi = min(i, j), max(i, j); spans.append((lo, hi, w + 46))
            elif it['t'] == 'note':
                lines = wrap(it['text'], 220, 12); it['lines'] = lines
                w = max(tw(l, 12) for l in lines) + 24; it['w'] = w
                k = idx.get(it['who'][0], 0) if it['who'] else 0
                if it['pos'] == 'right' and k < n - 1: spans.append((k, k + 1, w + 24))
            elif it['t'] == 'ref':
                it['lines'] = wrap(it['text'], 380, 12.5)
            elif it['t'] == 'frag':
                for s in it['sections']: walk(s['body'])
    walk(model['items'])
    for lo, hi, need in sorted(spans, key=lambda s: s[1] - s[0]):
        cur = sum(gaps[lo:hi])
        if cur < need:
            extra = (need - cur) / (hi - lo)
            for k in range(lo, hi): gaps[k] += extra
    X = [0.0]
    for g in gaps: X.append(X[-1] + g)
    off = PW[0] / 2 + 20
    X = [x + off for x in X]
    out = []; num = [0]
    y0 = HEAD_H
    y = [y0 + 26]
    frags = []   # (x1,y1,x2,y2,kind,guards[(y,guard)], depth)

    def involved(items, acc):
        for it in items:
            if it['t'] == 'msg': acc.update([idx[it['a']], idx[it['b']]])
            elif it['t'] in ('note', 'ref'):
                acc.update(idx[w] for w in it['who'] if w in idx)
            elif it['t'] == 'frag':
                for s in it['sections']: involved(s['body'], acc)
        return acc

    def selfw(items, acc):
        for it in items:
            if it['t'] == 'msg' and it['a'] == it['b']:
                acc.append((idx[it['a']], max(tw(l, FS) for l in it['lines'])))
            elif it['t'] == 'note' and it['pos'] == 'right' and it['who']:
                acc.append((idx[it['who'][0]], it['w']))
            elif it['t'] == 'frag':
                for s in it['sections']: selfw(s['body'], acc)
        return acc

    def draw(items, depth):
        for it in items:
            t = it['t']
            if t == 'msg':
                i, j = idx[it['a']], idx[it['b']]
                lines = it['lines']; th = len(lines) * 16
                num[0] += 1
                if i == j:
                    x = X[i]; yt = y[0] + th
                    out.append(mtext(x + 30, y[0] + 4, lines, FS, 400, C['ink'], 'start', 16))
                    yy = yt + 4
                    dsh = ' stroke-dasharray="6 4"' if it['ret'] else ''
                    out.append(f'<path d="M{x:.1f},{yy:.1f} h34 v18 h-30" fill="none" stroke="{C["line"]}" stroke-width="1.5"{dsh}/>')
                    out.append(arrow_head(x + 3, yy + 18, -1, 0, 'open' if it['ret'] else 'fill'))
                    out.append(_num(x, yy, num[0]))
                    y[0] = yy + 18 + 22
                else:
                    x1, x2 = X[i], X[j]; d = 1 if x2 > x1 else -1
                    yy = y[0] + th + 2
                    out.append(mtext((x1 + x2) / 2, y[0] + 4, lines, FS, 400, C['ink'], 'middle', 16))
                    dash = ' stroke-dasharray="6 4"' if it['ret'] else ''
                    out.append(f'<line x1="{x1 + d*10:.1f}" y1="{yy:.1f}" x2="{x2 - d*2:.1f}" y2="{yy:.1f}" stroke="{C["line"]}" stroke-width="1.5"{dash}/>')
                    out.append(arrow_head(x2 - d * 1, yy, d, 0, 'open' if it['ret'] else 'fill'))
                    out.append(_num(x1, yy, num[0]))
                    y[0] = yy + 22
            elif t == 'sep':
                out.append(f'<line x1="{X[0]-40}" y1="{y[0]+8}" x2="{X[-1]+40}" y2="{y[0]+8}" stroke="{C["dash"]}" stroke-dasharray="3 3"/>')
                w = tw(it['text'], 12, 600) + 20
                cx = (X[0] + X[-1]) / 2
                out.append(f'<rect x="{cx-w/2:.1f}" y="{y[0]-3}" width="{w:.1f}" height="22" rx="4" fill="{C["grey"]}"/>')
                out.append(text(cx, y[0] + 12, it['text'], 12, 600, C['ink'], 'middle'))
                y[0] += 34
            elif t == 'note':
                lines = it['lines']; h = len(lines) * 16 + 14; w = it['w']
                ks = [idx[w_] for w_ in it['who'] if w_ in idx] or [0]
                if it['pos'] == 'right': nx = X[ks[0]] + 12
                elif it['pos'] == 'left': nx = X[ks[0]] - 12 - w
                else:
                    a, b = min(X[k] for k in ks), max(X[k] for k in ks)
                    w = max(w, b - a + 60); nx = (a + b) / 2 - w / 2
                ny = y[0]
                out.append(_note(nx, ny, w, h))
                out.append(mtext(nx + 12, ny + 19, lines, 12, 400, C['noteTx'], 'start', 16))
                y[0] += h + 14
            elif t == 'ref':
                ks = [idx[w_] for w_ in it['who'] if w_ in idx]
                a, b = min(X[k] for k in ks), max(X[k] for k in ks)
                lines = it['lines']; w = max(max(tw(l, 12.5, 600) for l in lines) + 40, b - a + 80)
                cx = (a + b) / 2; h = len(lines) * 16 + 30
                out.append(f'<rect x="{cx-w/2:.1f}" y="{y[0]:.1f}" width="{w:.1f}" height="{h}" rx="8" fill="{C["bg"]}" stroke="{C["dash"]}" stroke-width="1.2"/>')
                out.append(_tab(cx - w / 2, y[0], 'ref'))
                out.append(mtext(cx, y[0] + 26, lines, 12.5, 600, C['ink'], 'middle', 16))
                y[0] += h + 16
            elif t == 'frag':
                acc = involved([it], set()) or {0}
                lo, hi = min(acc), max(acc)
                sw = [w for k, w in selfw([it], []) if k == hi]
                right = X[hi] + max([28] + [w + 44 for w in sw])
                x1 = X[lo] - 34 + depth * 7; x2 = right + 10 - depth * 7
                if x2 < x1 + 220: x2 = x1 + 220
                ytop = y[0]; guards = []
                y[0] += 34
                for si, s in enumerate(it['sections']):
                    if si > 0:
                        guards.append(('sep', y[0] + 2)); y[0] += 12
                    if s['guard']: guards.append(('g', y[0] - (18 if si == 0 else 0), s['guard'], si))
                    if si > 0 and s['guard']: y[0] += 18
                    draw(s['body'], depth + 1)
                y[0] += 8
                frags.append((x1, ytop, x2, y[0], it['kind'], guards))
                y[0] += 14
    draw(model['items'], 0)
    H = y[0] + 20
    W = X[-1] + max(PW[-1] / 2, 40) + 20
    # ancho por fragmentos/notas
    for f in frags: W = max(W, f[2] + 20)
    svg = []
    # líneas de vida
    for k, a in enumerate(order):
        svg.append(f'<line x1="{X[k]:.1f}" y1="{y0:.1f}" x2="{X[k]:.1f}" y2="{H-6:.1f}" stroke="{C["dash"]}" stroke-width="1.2" stroke-dasharray="5 4"/>')
    # fragmentos (debajo de los mensajes)
    for x1, y1, x2, y2, kind, guards in frags:
        svg.append(f'<rect x="{x1:.1f}" y="{y1:.1f}" width="{x2-x1:.1f}" height="{y2-y1:.1f}" rx="8" fill="none" stroke="{C["dash"]}" stroke-width="1.2"/>')
        svg.append(_tab(x1, y1, kind))
        for g in guards:
            if g[0] == 'sep':
                svg.append(f'<line x1="{x1:.1f}" y1="{g[1]:.1f}" x2="{x2:.1f}" y2="{g[1]:.1f}" stroke="{C["dash"]}" stroke-width="1.1" stroke-dasharray="5 4"/>')
            else:
                gy = y1 + 16 if g[3] == 0 else g[1] + 4
                gx = x1 + (tw(kind, 11.5, 700) + 30 if g[3] == 0 else 10)
                svg.append(text(gx, gy + 3, f'[{g[2]}]', 12, 400, C['sub'], 'start', italic=True))
    # cabeceras
    for k, a in enumerate(order):
        p = parts[a]; cx = X[k]; w = PW[k]
        if p['kind'] == 'actor':
            svg.append(actor_svg(cx, 0, p['label']))
        elif p['kind'] == 'database':
            hh = 54; top = 2
            svg.append(f'<path d="M{cx-22},{top+8} v{hh-16} a22,8 0 0 0 44,0 v-{hh-16}" fill="{C["hdr"]}" stroke="{C["bd"]}" stroke-width="1.2"/>')
            svg.append(f'<ellipse cx="{cx}" cy="{top+8}" rx="22" ry="8" fill="{C["hdr"]}" stroke="{C["bd"]}" stroke-width="1.2"/>')
            svg.append(mtext(cx, top + hh + 14, p['lines'], 13, 600, C['accent'], 'middle', 16))
        else:
            h = len(p['lines']) * 17 + 18
            svg.append(f'<rect x="{cx-w/2:.1f}" y="{HEAD_H-h-6:.1f}" width="{w:.1f}" height="{h}" rx="12" fill="{C["hdr"]}" stroke="{C["bd"]}" stroke-width="1"/>')
            svg.append(mtext(cx, HEAD_H - h - 6 + 21, p['lines'], 13.5, 600, C['accent'], 'middle', 17))
    svg.extend(out)
    return ''.join(svg), W, H


def _num(x, y, n):
    return (f'<circle cx="{x:.1f}" cy="{y:.1f}" r="9" fill="{C["tbl"]}"/>'
            f'<text x="{x:.1f}" y="{y+3.6:.1f}" font-size="10" font-weight="700" fill="{C["bg"]}" text-anchor="middle">{n}</text>')

def _tab(x, y, kind):
    w = tw(kind, 11.5, 700) + 20
    return (f'<path d="M{x+8},{y} h{w-8} v14 l-8,8 h-{w-8} a8,8 0 0 1 -8,-8 v-6 a8,8 0 0 1 8,-8 z" fill="{C["grey"]}" stroke="{C["dash"]}" stroke-width="1.2"/>'
            f'<text x="{x+w/2:.1f}" y="{y+15:.1f}" font-size="11.5" font-weight="700" fill="{C["ink"]}" text-anchor="middle">{kind}</text>')

def _note(x, y, w, h):
    f = 12
    return (f'<path d="M{x},{y} h{w-f} l{f},{f} v{h-f} h-{w} z" fill="{C["noteBg"]}"/>'
            f'<path d="M{x+w-f},{y} v{f} h{f} z" fill="{C["noteFold"]}"/>')
