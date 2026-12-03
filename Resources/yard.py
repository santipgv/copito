"""Muñeco de nieve (por piezas, mismo lienzo) y árbol de Navidad, a 2x."""
import math, json, sys, os
import cairo

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)

def rgb(h, a=1.0):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (a,)

OUTL = rgb("#33415c")

def surf(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); c = cairo.Context(s)
    c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    return s, c

def ellipse(c, cx, cy, rx, ry, rot=0):
    c.save(); c.translate(cx, cy); c.rotate(rot); c.scale(rx, ry); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()

# ------------------------------------------------------------ muñeco
SW, SH = 120, 196
BALLS = {"base": (60, 152, 38), "mid": (60, 100, 27), "head": (60, 60, 19)}

def snow_ball(c, cx, cy, r):
    g = cairo.RadialGradient(cx - r * 0.35, cy - r * 0.4, r * 0.1, cx, cy, r)
    g.add_color_stop_rgba(0, 1, 1, 1, 1); g.add_color_stop_rgba(0.65, 0.93, 0.96, 1, 1); g.add_color_stop_rgba(1, 0.74, 0.83, 0.95, 1)
    c.arc(cx, cy, r, 0, 2 * math.pi); c.set_source(g); c.fill_preserve()
    c.set_source_rgba(*OUTL[:3], 0.55); c.set_line_width(1.6); c.stroke()
    # granitos de nieve
    import random
    rnd = random.Random(int(cx * 7 + cy))
    for _ in range(int(r * 0.8)):
        a = rnd.uniform(0, 2 * math.pi); d = rnd.uniform(0, r * 0.9)
        c.arc(cx + math.cos(a) * d, cy + math.sin(a) * d, rnd.uniform(0.4, 1.1), 0, 2 * math.pi)
        c.set_source_rgba(0.7, 0.8, 0.95, 0.35); c.fill()

def snowman_part(name):
    s, c = surf(SW, SH)
    if name in BALLS:
        cx, cy, r = BALLS[name]
        if name == "base":   # sombra en el suelo
            ellipse(c, cx, cy + r - 2, r * 0.95, 5); c.set_source_rgba(0.1, 0.15, 0.3, 0.25); c.fill()
        snow_ball(c, cx, cy, r)
    elif name == "face":
        hx, hy, hr = BALLS["head"]
        # ojos y sonrisa de carbón
        for ex in (-6.5, 6.5):
            ellipse(c, hx + ex, hy - 4, 2.6, 2.9); c.set_source_rgba(0.12, 0.12, 0.14, 1); c.fill()
            ellipse(c, hx + ex - 0.8, hy - 5, 0.8, 0.8); c.set_source_rgba(1, 1, 1, 0.8); c.fill()
        for k in range(5):
            a = math.pi * (0.25 + 0.5 * k / 4)
            ellipse(c, hx + math.cos(a) * 10, hy + 2 + math.sin(a) * 7, 1.4, 1.4); c.set_source_rgba(0.12, 0.12, 0.14, 1); c.fill()
        # nariz de zanahoria
        c.move_to(hx - 1, hy - 1.5); c.line_to(hx + 19, hy + 1.5); c.line_to(hx - 1, hy + 3.5); c.close_path()
        c.set_source_rgba(*rgb("#f07c1b")); c.fill_preserve(); c.set_source_rgba(*rgb("#b5530c")); c.set_line_width(1); c.stroke()
        for k in (5, 10):
            c.move_to(hx + k, hy - 0.5 + k * 0.08); c.line_to(hx + k + 1.5, hy + 2.5); c.set_source_rgba(*rgb("#b5530c")); c.set_line_width(0.8); c.stroke()
        # botones
        mx, my, mr = BALLS["mid"]
        for by in (my - 10, my + 2, my + 14):
            ellipse(c, mx, by, 2.6, 2.6); c.set_source_rgba(0.12, 0.12, 0.14, 1); c.fill()
        # bufanda
        c.move_to(hx - 18, hy + 15); c.curve_to(hx - 8, hy + 22, hx + 8, hy + 22, hx + 18, hy + 15)
        c.line_to(hx + 17, hy + 22); c.curve_to(hx + 8, hy + 28, hx - 8, hy + 28, hx - 17, hy + 22); c.close_path()
        c.set_source_rgba(*rgb("#d62f3a")); c.fill_preserve(); c.set_source_rgba(*rgb("#8e1a23")); c.set_line_width(1.2); c.stroke()
        c.move_to(hx + 8, hy + 23); c.line_to(hx + 16, hy + 44); c.line_to(hx + 7, hy + 46); c.line_to(hx + 2, hy + 25); c.close_path()
        c.set_source_rgba(*rgb("#d62f3a")); c.fill_preserve(); c.set_source_rgba(*rgb("#8e1a23")); c.stroke()
        for k in range(3):
            c.move_to(hx - 12 + k * 9, hy + 18 + abs(k - 1) * -1); c.line_to(hx - 9 + k * 9, hy + 25)
            c.set_source_rgba(1, 1, 1, 0.7); c.set_line_width(2.2); c.stroke()
        for k in range(4):
            c.move_to(hx + 7.5 + k * 2.2, hy + 45); c.line_to(hx + 8 + k * 2.2, hy + 49)
            c.set_source_rgba(*rgb("#d62f3a")); c.set_line_width(1.4); c.stroke()
        # sombrero de copa
        ellipse(c, hx, hy - 16, 22, 4.5); c.set_source_rgba(*rgb("#1e1e24")); c.fill()
        c.rectangle(hx - 13, hy - 44, 26, 28); c.set_source_rgba(*rgb("#1e1e24")); c.fill()
        ellipse(c, hx, hy - 44, 13, 3); c.set_source_rgba(*rgb("#2c2c36")); c.fill()
        c.rectangle(hx - 13, hy - 23, 26, 5); c.set_source_rgba(*rgb("#d62f3a")); c.fill()
        # ramita de acebo en el sombrero
        for dx, dy, rot in ((5, -24, 0.5), (10, -25, -0.4)):
            ellipse(c, hx + dx, hy + dy, 4.5, 2, rot); c.set_source_rgba(*rgb("#2e8b57")); c.fill()
        for dx in (6.5, 9):
            ellipse(c, hx + dx, hy - 21.5, 1.6, 1.6); c.set_source_rgba(*rgb("#e0233a")); c.fill()
    elif name == "arms":
        mx, my, mr = BALLS["mid"]
        c.set_source_rgba(*rgb("#6b4423")); c.set_line_width(2.6)
        c.move_to(mx - mr + 2, my - 4); c.line_to(mx - mr - 22, my - 22); c.stroke()
        c.set_line_width(1.8)
        c.move_to(mx - mr - 12, my - 14); c.line_to(mx - mr - 14, my - 24); c.stroke()
        c.move_to(mx - mr - 20, my - 20); c.line_to(mx - mr - 28, my - 22); c.stroke()
        c.move_to(mx - mr - 20, my - 20); c.line_to(mx - mr - 24, my - 28); c.stroke()
        c.set_line_width(2.6)
        c.move_to(mx + mr - 2, my - 4); c.line_to(mx + mr + 22, my - 26); c.stroke()
        c.set_line_width(1.8)
        c.move_to(mx + mr + 12, my - 16); c.line_to(mx + mr + 18, my - 12); c.stroke()
        c.move_to(mx + mr + 20, my - 24); c.line_to(mx + mr + 28, my - 26); c.stroke()
        c.move_to(mx + mr + 20, my - 24); c.line_to(mx + mr + 23, my - 33); c.stroke()
    return s

# ------------------------------------------------------------ árbol
TW, TH = 170, 236
TIERS = [  # (y arriba, y abajo, medio ancho abajo)
    (34, 104, 44), (70, 152, 62), (112, 204, 80)]
CX = TW / 2

def tree_body():
    s, c = surf(TW, TH)
    # sombra y tronco
    ellipse(c, CX, 222, 62, 7); c.set_source_rgba(0.1, 0.15, 0.3, 0.22); c.fill()
    c.rectangle(CX - 10, 196, 20, 26); c.set_source_rgba(*rgb("#7a4a26")); c.fill()
    c.rectangle(CX - 10, 196, 6, 26); c.set_source_rgba(*rgb("#5c3519")); c.fill()
    for i, (top, bot, hw) in enumerate(reversed(TIERS)):
        # pisos de abajo a arriba: festón en la base
        c.move_to(CX, top)
        c.curve_to(CX + hw * 0.4, top + (bot - top) * 0.45, CX + hw * 0.8, bot - 14, CX + hw, bot)
        n = 5
        for k in range(n):
            x0 = CX + hw - (2 * hw) * (k / n); x1 = CX + hw - (2 * hw) * ((k + 1) / n)
            c.curve_to(x0 - 4, bot + 7, x1 + 4, bot + 7, x1, bot)
        c.curve_to(CX - hw * 0.8, bot - 14, CX - hw * 0.4, top + (bot - top) * 0.45, CX, top)
        g = cairo.LinearGradient(CX - hw, 0, CX + hw, 0)
        g.add_color_stop_rgba(0, *rgb("#1f6b3b")[:3], 1); g.add_color_stop_rgba(0.45, *rgb("#2f8f4e")[:3], 1); g.add_color_stop_rgba(1, *rgb("#1a5a32")[:3], 1)
        c.set_source(g); c.fill_preserve()
        c.set_source_rgba(*rgb("#11402a")); c.set_line_width(1.6); c.stroke()
        # nieve en el borde
        for k in range(5):
            x0 = CX + hw - (2 * hw) * (k / 5); x1 = CX + hw - (2 * hw) * ((k + 1) / 5)
            xm = (x0 + x1) / 2
            ellipse(c, xm, bot + 1, abs(x0 - x1) * 0.42, 3.6); c.set_source_rgba(0.96, 0.98, 1, 0.95); c.fill()
        ellipse(c, CX - hw * 0.15, top + 10, hw * 0.12, 3); c.set_source_rgba(0.96, 0.98, 1, 0.85); c.fill()
    return s

def candy_cane():
    s, c = surf(20, 36)
    path = lambda: (c.move_to(13, 34), c.line_to(13, 10), c.arc_negative(8, 10, 5, 0, math.pi))
    path(); c.set_line_width(5.4); c.set_source_rgba(*rgb("#7a1520")); c.stroke()
    path(); c.set_line_width(4); c.set_source_rgba(1, 1, 1, 1); c.stroke()
    c.set_line_width(1.8); c.set_source_rgba(*rgb("#e0233a"))
    for y in range(12, 34, 5):
        c.move_to(11, y + 2); c.line_to(15, y - 1); c.stroke()
    c.move_to(10, 7); c.line_to(13, 9); c.stroke(); c.move_to(4.5, 9); c.line_to(6, 6); c.stroke()
    return s

def anchors():
    """Puntos (en puntos, y hacia arriba, lienzo TW/2 x TH/2) para luces, bolas y bastones."""
    hp = TH / 2
    def to_pt(x, y): return [round(x / 2, 1), round(hp - y / 2, 1)]
    lights, baubles, canes = [], [], []
    for i, (top, bot, hw) in enumerate(TIERS):
        # guirnalda en diagonal por cada piso
        nl = (5, 7, 8)[i]
        for k in range(nl):
            t = (k + 0.5) / nl
            y = top + (bot - top) * (0.35 + 0.55 * t)
            span = hw * ((y - top) / (bot - top)) * 0.8
            x = CX - span + 2 * span * t
            lights.append(to_pt(x, y - 4 * math.sin(t * math.pi)))
        for k in range(3):
            t = (k + 0.5) / 3
            y = top + (bot - top) * (0.75 + 0.1 * ((k + i) % 2))
            span = hw * ((y - top) / (bot - top)) * 0.7
            baubles.append(to_pt(CX - span + 2 * span * t, y))
    for (x, y) in [(CX - 40, 170), (CX + 32, 160), (CX - 22, 122), (CX + 20, 86)]:
        canes.append(to_pt(x, y))
    return {"size": [TW / 2, TH / 2], "lights": lights, "baubles": baubles, "canes": canes, "star": to_pt(CX, 30)}

if __name__ == "__main__":
    for p in ("base", "mid", "head", "face", "arms"):
        snowman_part(p).write_to_png(f"{OUT}/snowman_{p}.png")
    tree_body().write_to_png(f"{OUT}/tree.png")
    candy_cane().write_to_png(f"{OUT}/candycane.png")
    print(json.dumps(anchors()))
