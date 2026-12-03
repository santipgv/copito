"""Sprites de Copito dibujados en vectorial con cairo, a 2x (Retina).

Todos miran a la derecha; la app los voltea si van hacia la izquierda.
"""
import math, os, sys
import cairo

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)
S = 2  # escala Retina

def rgb(h, a=1.0):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (a,)

OUTLINE = rgb("#2a1a14")

def surface(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(w * S), int(h * S))
    c = cairo.Context(s)
    c.scale(S, S)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    return s, c

def fill_stroke(c, fill, lw=1.2, stroke=OUTLINE):
    c.set_source_rgba(*fill)
    c.fill_preserve()
    c.set_source_rgba(*stroke)
    c.set_line_width(lw)
    c.stroke()

def ellipse(c, cx, cy, rx, ry, rot=0):
    c.save()
    c.translate(cx, cy)
    c.rotate(rot)
    c.scale(rx, ry)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()

def leg(c, x, y, length, angle, width=3.2, color=None, hoof=None):
    """Pata desde (x, y) hacia abajo con un ángulo (radianes, 0 = vertical)."""
    ex = x + math.sin(angle) * length
    ey = y + math.cos(angle) * length
    c.set_line_width(width + 2)
    c.set_source_rgba(*OUTLINE)
    c.move_to(x, y); c.line_to(ex, ey); c.stroke()
    c.set_line_width(width)
    c.set_source_rgba(*color)
    c.move_to(x, y); c.line_to(ex, ey); c.stroke()
    if hoof:
        ellipse(c, ex + math.sin(angle) * 1, ey, width * 0.6, width * 0.45)
        c.set_source_rgba(*hoof); c.fill()

# ---------------------------------------------------------------- Papá Noel
def reindeer(c, x, y, frame, lead=False):
    body = rgb("#9a5b34"); dark = rgb("#6e3f22"); belly = rgb("#d9b48a")
    # patas al galope: dos poses
    if frame == 0:
        angs = [(-0.9, -0.6), (0.9, 0.7)]   # traseras atrás, delanteras adelante
    else:
        angs = [(0.25, 0.4), (-0.3, -0.15)]  # recogidas
    for i, a in enumerate(angs[0]):
        leg(c, x - 9 + i * 3, y + 4, 11, a, 3, dark, rgb("#2a1a14"))
    # cuerpo
    ellipse(c, x, y, 15, 7.5, -0.05)
    fill_stroke(c, body)
    ellipse(c, x + 1, y + 3, 9, 3.5)
    c.set_source_rgba(*belly); c.fill()
    for i, a in enumerate(angs[1]):
        leg(c, x + 8 + i * 3, y + 4, 11, a, 3, body, rgb("#2a1a14"))
    # cola
    ellipse(c, x - 15, y - 3, 3, 2.2, -0.6)
    fill_stroke(c, rgb("#f3eadf"), 0.9)
    # cuello y cabeza
    c.move_to(x + 10, y - 3); c.curve_to(x + 15, y - 8, x + 17, y - 12, x + 19, y - 15)
    c.line_to(x + 23, y - 13); c.curve_to(x + 21, y - 8, x + 18, y - 3, x + 13, y + 1)
    c.close_path(); fill_stroke(c, body)
    ellipse(c, x + 23, y - 15, 6, 4.2, 0.25)
    fill_stroke(c, body)
    ellipse(c, x + 28, y - 13, 2.6, 2.2)
    fill_stroke(c, body)
    # nariz
    ellipse(c, x + 30, y - 12.5, 2.2 if lead else 1.4, 2.0 if lead else 1.2)
    c.set_source_rgba(*(rgb("#ff2d2d") if lead else rgb("#3a2116"))); c.fill()
    if lead:
        ellipse(c, x + 30, y - 12.5, 4.5, 4.2)
        c.set_source_rgba(1, 0.2, 0.2, 0.25); c.fill()
    # ojo y oreja
    ellipse(c, x + 24, y - 16.5, 0.9, 0.9); c.set_source_rgba(*OUTLINE); c.fill()
    ellipse(c, x + 19.5, y - 18, 2.6, 1.3, -0.6); fill_stroke(c, dark, 0.8)
    # cornamenta
    c.set_line_width(1.6); c.set_source_rgba(*rgb("#5a3a22"))
    for dx in (0, 2.5):
        bx, by = x + 21 + dx, y - 19
        c.move_to(bx, by); c.curve_to(bx - 1, by - 5, bx - 4, by - 8, bx - 7, by - 9); c.stroke()
        c.move_to(bx - 2, by - 5); c.line_to(bx + 1, by - 9); c.stroke()
        c.move_to(bx - 4.5, by - 7.5); c.line_to(bx - 4, by - 11); c.stroke()
    # arnés
    c.set_line_width(2); c.set_source_rgba(*rgb("#b3261e"))
    c.move_to(x + 9, y - 6); c.line_to(x + 7, y + 6); c.stroke()
    for k in range(3):
        ellipse(c, x + 8.6 - k * 0.6, y - 3 + k * 3.6, 1.1, 1.1)
        c.set_source_rgba(*rgb("#f2c14e")); c.fill()

def santa_sleigh(frame):
    W, H = 300, 92
    s, c = surface(W, H)
    # riendas
    c.set_line_width(1.1); c.set_source_rgba(*rgb("#c79a3a"))
    c.move_to(78, 46); c.curve_to(120, 58, 160, 50, 268, 46); c.stroke()
    # renos (de atrás a delante)
    for i, rx in enumerate([140, 190, 240]):
        reindeer(c, rx, 56 + (1.5 if (i + frame) % 2 else -1.5), (frame + i) % 2, lead=(i == 2))
    # saco
    c.move_to(18, 52); c.curve_to(6, 40, 14, 18, 30, 20); c.curve_to(44, 16, 50, 34, 44, 52)
    c.close_path(); fill_stroke(c, rgb("#8a5a2b"))
    c.move_to(26, 22); c.curve_to(28, 17, 34, 15, 36, 20); c.set_source_rgba(*OUTLINE); c.set_line_width(1); c.stroke()
    # regalos asomando
    for gx, gy, col in [(22, 16, "#2f8f5b"), (32, 13, "#3b6fd1")]:
        c.rectangle(gx, gy, 9, 8); fill_stroke(c, rgb(col), 0.9)
        c.set_source_rgba(*rgb("#f2c14e")); c.rectangle(gx + 3.6, gy, 1.8, 8); c.fill()
    # Papá Noel
    # cuerpo
    c.move_to(46, 52); c.curve_to(44, 36, 50, 28, 60, 28); c.curve_to(70, 28, 76, 36, 74, 52); c.close_path()
    fill_stroke(c, rgb("#d42b2b"))
    # brazo con riendas
    c.move_to(66, 38); c.curve_to(72, 40, 76, 44, 78, 46); c.set_line_width(5); c.set_source_rgba(*OUTLINE); c.stroke()
    c.move_to(66, 38); c.curve_to(72, 40, 76, 44, 78, 46); c.set_line_width(3.4); c.set_source_rgba(*rgb("#d42b2b")); c.stroke()
    ellipse(c, 79, 46.5, 2.6, 2.4); fill_stroke(c, rgb("#2a2a2a"), 0.8)
    # cara
    ellipse(c, 62, 22, 7, 7); fill_stroke(c, rgb("#f6c9a8"))
    # barba
    c.move_to(55, 22); c.curve_to(54, 34, 60, 38, 64, 37); c.curve_to(70, 36, 71, 28, 69, 22)
    c.curve_to(66, 26, 58, 26, 55, 22); fill_stroke(c, rgb("#ffffff"), 0.9)
    # bigote, nariz, ojo
    ellipse(c, 65, 24.5, 3.2, 1.6); fill_stroke(c, rgb("#ffffff"), 0.7)
    ellipse(c, 66.5, 22.5, 1.5, 1.3); c.set_source_rgba(*rgb("#ec8b7a")); c.fill()
    ellipse(c, 65, 19.5, 0.9, 0.9); c.set_source_rgba(*OUTLINE); c.fill()
    # gorro
    c.move_to(55, 18); c.curve_to(56, 8, 66, 6, 70, 12); c.curve_to(73, 10, 76, 13, 78, 17)
    c.line_to(70, 16); c.curve_to(66, 14, 60, 15, 55, 18); fill_stroke(c, rgb("#d42b2b"))
    ellipse(c, 62.5, 16.8, 8.5, 2.4, -0.08); fill_stroke(c, rgb("#ffffff"), 0.9)
    ellipse(c, 78.5, 17.5, 2.6, 2.6); fill_stroke(c, rgb("#ffffff"), 0.9)
    # trineo
    c.move_to(8, 46); c.line_to(86, 46); c.curve_to(92, 46, 94, 52, 90, 60)
    c.curve_to(86, 68, 72, 70, 56, 70); c.line_to(22, 70); c.curve_to(10, 70, 6, 60, 8, 46)
    c.close_path(); fill_stroke(c, rgb("#c0262d"), 1.3)
    c.move_to(12, 52); c.line_to(84, 52); c.set_line_width(2.2); c.set_source_rgba(*rgb("#f2c14e")); c.stroke()
    for sx in (30, 50, 70):
        ellipse(c, sx, 60, 3, 3); c.set_source_rgba(*rgb("#f2c14e")); c.fill()
    # patín
    c.set_line_width(4.2); c.set_source_rgba(*OUTLINE)
    c.move_to(10, 80); c.line_to(86, 80); c.curve_to(98, 80, 102, 72, 96, 66); c.stroke()
    c.set_line_width(2.6); c.set_source_rgba(*rgb("#e3b341"))
    c.move_to(10, 80); c.line_to(86, 80); c.curve_to(98, 80, 102, 72, 96, 66); c.stroke()
    for px in (24, 66):
        c.set_line_width(2.4); c.set_source_rgba(*rgb("#e3b341"))
        c.move_to(px, 70); c.line_to(px, 79); c.stroke()
    return s

# ---------------------------------------------------------------- Reyes Magos
KINGS = {
    # nombre: (manto, ribete, piel, barba)
    "melchor": ("#7b2cbf", "#f2c14e", "#f3c9a5", "#f5f5f5"),
    "gaspar": ("#1f6fb2", "#f2c14e", "#e9b48c", "#b5651d"),
    "baltasar": ("#2e8b57", "#f2c14e", "#6b4226", None),
}

def camel_king(frame, king):
    W, H = 130, 124
    s, c = surface(W, H)
    robe, trim, skin, beard = KINGS[king]
    fur = rgb("#d6a35c"); fur_d = rgb("#b07d3a")
    bx, by = 58, 78
    # patas (dos poses)
    # zancada: en cada fotograma un par abierto y el otro recogido
    far = [(0.12, -0.12), (-0.32, 0.32)][frame]
    near = [(-0.32, 0.32), (0.12, -0.12)][frame]
    leg(c, bx - 18, by + 6, 30, far[0], 4, fur_d, rgb("#5a3a22"))
    leg(c, bx + 18, by + 6, 30, far[1], 4, fur_d, rgb("#5a3a22"))
    # cuerpo y joroba
    c.move_to(bx - 30, by + 2)
    c.curve_to(bx - 32, by - 14, bx - 18, by - 18, bx - 8, by - 26)
    c.curve_to(bx + 2, by - 34, bx + 16, by - 24, bx + 26, by - 12)
    c.curve_to(bx + 34, by - 6, bx + 32, by + 10, bx + 22, by + 12)
    c.line_to(bx - 22, by + 12); c.curve_to(bx - 30, by + 12, bx - 31, by + 8, bx - 30, by + 2)
    fill_stroke(c, fur)
    # cola
    c.move_to(bx - 30, by - 6); c.curve_to(bx - 38, by - 2, bx - 38, by + 8, bx - 35, by + 14)
    c.set_line_width(2); c.set_source_rgba(*OUTLINE); c.stroke()
    # manta
    c.move_to(bx - 20, by - 18); c.curve_to(bx - 10, by - 28, bx + 10, by - 28, bx + 20, by - 16)
    c.line_to(bx + 16, by + 2); c.line_to(bx - 16, by + 2); c.close_path()
    fill_stroke(c, rgb("#b3261e"))
    c.move_to(bx - 16, by + 1); c.line_to(bx + 16, by + 1)
    c.set_line_width(2.4); c.set_source_rgba(*rgb(trim)); c.stroke()
    for k in range(5):
        ellipse(c, bx - 12 + k * 6, by + 4.5, 1.6, 2.2); c.set_source_rgba(*rgb(trim)); c.fill()
    # cuello y cabeza
    c.move_to(bx + 24, by - 8)
    c.curve_to(bx + 34, by - 14, bx + 34, by - 30, bx + 40, by - 40)
    c.curve_to(bx + 44, by - 46, bx + 54, by - 46, bx + 58, by - 42)
    c.curve_to(bx + 62, by - 38, bx + 60, by - 33, bx + 54, by - 33)
    c.curve_to(bx + 48, by - 33, bx + 46, by - 30, bx + 44, by - 24)
    c.curve_to(bx + 40, by - 12, bx + 36, by - 2, bx + 28, by + 2)
    c.close_path(); fill_stroke(c, fur)
    ellipse(c, bx + 50, by - 41, 1.1, 1.1); c.set_source_rgba(*OUTLINE); c.fill()
    ellipse(c, bx + 44, by - 45, 2.4, 1.3, -0.7); fill_stroke(c, fur_d, 0.8)
    ellipse(c, bx + 58.5, by - 38.5, 1, 0.8); c.set_source_rgba(*OUTLINE); c.fill()
    # bridas con borla
    c.set_line_width(1.2); c.set_source_rgba(*rgb(trim))
    c.move_to(bx + 46, by - 36); c.line_to(bx + 56, by - 36); c.stroke()
    ellipse(c, bx + 47, by - 31, 1.8, 2.4); c.set_source_rgba(*rgb("#b3261e")); c.fill()
    # patas de delante
    leg(c, bx - 14, by + 8, 30, near[0], 4.4, fur, rgb("#5a3a22"))
    leg(c, bx + 22, by + 8, 30, near[1], 4.4, fur, rgb("#5a3a22"))
    # el Rey
    kx, ky = bx - 2, by - 30
    c.move_to(kx - 12, ky + 4); c.curve_to(kx - 12, ky - 12, kx - 6, ky - 22, kx, ky - 22)
    c.curve_to(kx + 6, ky - 22, kx + 12, ky - 12, kx + 12, ky + 4); c.close_path()
    fill_stroke(c, rgb(robe))
    c.move_to(kx, ky - 20); c.line_to(kx, ky + 3); c.set_line_width(1.6); c.set_source_rgba(*rgb(trim)); c.stroke()
    # regalo en brazos
    c.rectangle(kx + 5, ky - 10, 9, 8); fill_stroke(c, rgb(trim), 0.9)
    c.rectangle(kx + 8.6, ky - 10, 1.8, 8); c.set_source_rgba(*rgb("#b3261e")); c.fill()
    # cabeza
    ellipse(c, kx + 1, ky - 28, 6.2, 6.6); fill_stroke(c, rgb(skin))
    if beard:
        c.move_to(kx - 4.5, ky - 27); c.curve_to(kx - 4, ky - 18, kx + 6, ky - 18, kx + 6.5, ky - 27)
        c.curve_to(kx + 3, ky - 24, kx - 1, ky - 24, kx - 4.5, ky - 27); fill_stroke(c, rgb(beard), 0.8)
    ellipse(c, kx + 3.5, ky - 29.5, 0.9, 0.9); c.set_source_rgba(*OUTLINE); c.fill()
    # corona
    c.move_to(kx - 6, ky - 33); c.line_to(kx - 6, ky - 40); c.line_to(kx - 3, ky - 36)
    c.line_to(kx + 1, ky - 42); c.line_to(kx + 4, ky - 36); c.line_to(kx + 7.5, ky - 40)
    c.line_to(kx + 7.5, ky - 33); c.close_path(); fill_stroke(c, rgb("#f2c14e"), 0.9)
    for jx, col in [(kx - 1.5, "#d7263d"), (kx + 3.5, "#1f6fb2")]:
        ellipse(c, jx, ky - 34.8, 1.1, 1.1); c.set_source_rgba(*rgb(col)); c.fill()
    return s

# ---------------------------------------------------------------- Elfo
def elf(frame):
    W, H = 30, 44
    s, c = surface(W, H)
    x = 14
    green = rgb("#2e9d4f"); dgreen = rgb("#1f6e37"); skin = rgb("#f4c7a1")
    # piernas a rayas
    angs = [(0.35, -0.35), (-0.35, 0.35)][frame]
    for i, a in enumerate(angs):
        lx = x - 2 + i * 4
        ex = lx + math.sin(a) * 10; ey = 30 + math.cos(a) * 10
        c.set_line_width(4.6); c.set_source_rgba(*OUTLINE); c.move_to(lx, 30); c.line_to(ex, ey); c.stroke()
        c.set_line_width(3.2); c.set_source_rgba(*rgb("#ffffff")); c.move_to(lx, 30); c.line_to(ex, ey); c.stroke()
        for k in (0.3, 0.7):
            c.set_source_rgba(*rgb("#d42b2b"))
            ellipse(c, lx + (ex - lx) * k, 30 + (ey - 30) * k, 1.7, 1.2, a); c.fill()
        # zapato con punta
        c.move_to(ex - 2, ey - 1); c.curve_to(ex + 2, ey + 2, ex + 5, ey + 1, ex + 6, ey - 2.5)
        c.line_to(ex + 2, ey - 1.5); c.close_path(); fill_stroke(c, dgreen, 0.8)
    # túnica
    c.move_to(x - 6, 31); c.curve_to(x - 7, 22, x - 4, 17, x, 17); c.curve_to(x + 4, 17, x + 7, 22, x + 6, 31)
    c.line_to(x + 3, 29); c.line_to(x, 32); c.line_to(x - 3, 29); c.close_path(); fill_stroke(c, green)
    c.rectangle(x - 6, 24, 12, 2.4); c.set_source_rgba(*rgb("#6b3e1f")); c.fill()
    c.rectangle(x - 1.2, 23.6, 2.6, 3.2); c.set_source_rgba(*rgb("#f2c14e")); c.fill()
    # brazo saludando
    wave = [(-0.9, 0), (-1.4, 0)][frame][0]
    ax, ay = x + 5, 20
    ex, ey = ax + math.sin(-wave) * 8, ay - math.cos(-wave) * 8 * (1 if frame else 0.6)
    c.set_line_width(3.8); c.set_source_rgba(*OUTLINE); c.move_to(ax, ay); c.line_to(ex, ey); c.stroke()
    c.set_line_width(2.6); c.set_source_rgba(*green); c.move_to(ax, ay); c.line_to(ex, ey); c.stroke()
    ellipse(c, ex, ey, 1.8, 1.8); fill_stroke(c, skin, 0.7)
    # cabeza
    ellipse(c, x, 12, 5.2, 5.2); fill_stroke(c, skin)
    c.move_to(x + 4.5, 11); c.line_to(x + 8, 8.5); c.line_to(x + 5, 13); fill_stroke(c, skin, 0.8)  # oreja
    ellipse(c, x + 2, 11.5, 0.8, 0.9); c.set_source_rgba(*OUTLINE); c.fill()
    ellipse(c, x + 3.6, 13.6, 1.2, 0.9); c.set_source_rgba(*rgb("#f29c8f")); c.fill()
    c.arc(x + 1.5, 13.5, 2, 0.3, 1.6); c.set_line_width(0.8); c.set_source_rgba(*OUTLINE); c.stroke()
    # gorro con cascabel
    c.move_to(x - 5.5, 10); c.curve_to(x - 4, 2, x + 2, -1, x - 8, 3)
    c.curve_to(x - 10, 4, x - 11, 6, x - 12, 9)
    c.move_to(x - 5.5, 10); c.curve_to(x - 2, 1, x + 4, 2, x + 5.5, 9.5); c.line_to(x - 5.5, 10)
    fill_stroke(c, green, 1)
    c.move_to(x - 1, 3); c.curve_to(x - 6, 1, x - 9, 3, x - 12, 8.5); c.set_line_width(4); c.set_source_rgba(*OUTLINE); c.stroke()
    c.move_to(x - 1, 3); c.curve_to(x - 6, 1, x - 9, 3, x - 12, 8.5); c.set_line_width(2.6); c.set_source_rgba(*green); c.stroke()
    ellipse(c, x - 12.4, 9.6, 1.9, 1.9); fill_stroke(c, rgb("#f2c14e"), 0.7)
    c.rectangle(x - 6.4, 8.8, 12.8, 2.4); c.set_source_rgba(*rgb("#d42b2b")); c.fill()
    return s

if __name__ == "__main__":
    for f in (0, 1):
        santa_sleigh(f).write_to_png(f"{OUT}/santa_{f}.png")
        elf(f).write_to_png(f"{OUT}/elf_{f}.png")
        for k in KINGS:
            camel_king(f, k).write_to_png(f"{OUT}/king_{k}_{f}.png")
    print("ok")

# ---------------------------------------------------------------- Quitanieves
def snowplow(frame):
    """Mira a la IZQUIERDA (empuja la nieve hacia la izquierda)."""
    W, H = 132, 70
    s, c = surface(W, H)
    yellow = rgb("#f4b400"); dyellow = rgb("#c98a00"); glass = rgb("#9fd3ff")
    # pala (izquierda)
    c.move_to(4, 40); c.curve_to(2, 52, 6, 62, 14, 64); c.line_to(30, 64); c.line_to(30, 40)
    c.curve_to(20, 38, 10, 38, 4, 40); fill_stroke(c, rgb("#e8e8ee"), 1.3)
    for k in range(4):
        c.move_to(8 + k * 6, 44); c.line_to(8 + k * 6, 62)
        c.set_line_width(1); c.set_source_rgba(*rgb("#ff6a00")); c.stroke()
    # brazo de la pala
    c.rectangle(28, 48, 12, 6); fill_stroke(c, rgb("#555c66"), 1)
    # chasis
    c.move_to(38, 58); c.line_to(38, 36); c.line_to(80, 36); c.line_to(80, 24)
    c.curve_to(80, 20, 84, 18, 88, 18); c.line_to(112, 18); c.curve_to(118, 18, 122, 24, 122, 30)
    c.line_to(124, 58); c.close_path(); fill_stroke(c, yellow, 1.3)
    # cabina
    c.move_to(88, 22); c.line_to(110, 22); c.curve_to(114, 22, 116, 26, 116, 30); c.line_to(116, 36); c.line_to(86, 36); c.line_to(86, 24)
    c.close_path(); fill_stroke(c, glass, 1)
    c.move_to(96, 23); c.line_to(90, 35); c.set_line_width(1.6); c.set_source_rgba(1, 1, 1, 0.7); c.stroke()
    # franjas
    for k in range(5):
        c.move_to(42 + k * 8, 46); c.line_to(48 + k * 8, 40)
        c.set_line_width(2.4); c.set_source_rgba(*rgb("#2a2a2a")); c.stroke()
    c.rectangle(38, 50, 86, 3); c.set_source_rgba(*dyellow); c.fill()
    # rotativo (parpadea)
    c.rectangle(97, 13, 8, 5); fill_stroke(c, rgb("#ff7a00") if frame == 0 else rgb("#ffcf70"), 0.9)
    if frame == 0:
        ellipse(c, 101, 15, 9, 6); c.set_source_rgba(1, 0.55, 0, 0.35); c.fill()
    # ruedas
    for wx in (56, 106):
        ellipse(c, wx, 59, 10, 10); fill_stroke(c, rgb("#2b2b2f"), 1.2)
        ellipse(c, wx, 59, 4.5, 4.5); fill_stroke(c, rgb("#b9bec7"), 0.8)
        for k in range(4):
            a = k * math.pi / 2 + (math.pi / 4 if frame else 0)
            c.move_to(wx + math.cos(a) * 5.5, 59 + math.sin(a) * 5.5)
            c.line_to(wx + math.cos(a) * 9, 59 + math.sin(a) * 9)
            c.set_line_width(1.6); c.set_source_rgba(*rgb("#4a4a52")); c.stroke()
    return s

def snowball():
    W = H = 26
    s, c = surface(W, H)
    pat = cairo.RadialGradient(10, 9, 1, 13, 13, 12)
    pat.add_color_stop_rgba(0, 1, 1, 1, 1)
    pat.add_color_stop_rgba(0.6, 0.9, 0.95, 1, 1)
    pat.add_color_stop_rgba(1, 0.68, 0.8, 0.95, 1)
    c.arc(13, 13, 11.2, 0, 2 * math.pi)
    c.set_source(pat); c.fill_preserve()
    c.set_source_rgba(0.45, 0.58, 0.8, 0.9); c.set_line_width(1); c.stroke()
    # brillo de hielo
    ellipse(c, 9, 8, 3, 2, -0.6); c.set_source_rgba(1, 1, 1, 0.95); c.fill()
    for (px, py) in [(16, 17), (11, 18), (18, 11)]:
        ellipse(c, px, py, 1, 1); c.set_source_rgba(0.6, 0.75, 0.95, 0.8); c.fill()
    return s

if __name__ == "__main__":
    for f in (0, 1):
        snowplow(f).write_to_png(f"{OUT}/plow_{f}.png")
    snowball().write_to_png(f"{OUT}/snowball.png")
