#!/usr/bin/env python3
"""OBSOLETO: borrador provisional de Copito. Los PNG copito_*.png actuales son el diseño v2
(320 px reducidos a 128 px). Si ejecutas este script, los sobrescribe con el borrador.

Copito, la mascota: un gorila blanco pequeño con gorro de Papá Noel.

Genera los fotogramas @2x (PNG transparente) que usa la app:
  copito_walk_0..5  andando sobre los nudillos, mirando a la derecha
  copito_sit_0..1   sentado, respirando
  copito_wave_0..3  sentado, saludando con la mano
Lienzo: 60x52 puntos (120x104 píxeles). Uso: python3 copito_sprites.py
"""
import math
import os
import cairo

W, H, S = 60, 52, 2
OUT = os.path.dirname(os.path.abspath(__file__))

FUR = (0.965, 0.957, 0.937)
FUR_FAR = (0.84, 0.85, 0.88)
LINE = (0.45, 0.48, 0.55)
SKIN = (0.93, 0.76, 0.72)
SKIN_DARK = (0.78, 0.55, 0.52)
EYE = (0.25, 0.55, 0.85)
RED = (0.80, 0.13, 0.15)
RED_DARK = (0.62, 0.08, 0.10)
WHITE = (1, 1, 1)


def surface():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W * S, H * S)
    c = cairo.Context(s)
    c.scale(S, S)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    return s, c


def fill_stroke(c, fill, line=LINE, width=0.9):
    c.set_source_rgb(*fill)
    c.fill_preserve()
    c.set_source_rgb(*line)
    c.set_line_width(width)
    c.stroke()


def ellipse(c, x, y, rx, ry, angle=0.0):
    c.save()
    c.translate(x, y)
    c.rotate(angle)
    c.scale(rx, ry)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()


def limb(c, a, b, width, color):
    """Brazo o pierna: trazo grueso con contorno."""
    c.set_line_width(width + 1.8)
    c.set_source_rgb(*LINE)
    c.move_to(*a)
    c.line_to(*b)
    c.stroke()
    c.set_line_width(width)
    c.set_source_rgb(*color)
    c.move_to(*a)
    c.line_to(*b)
    c.stroke()


def knuckle(c, x, y, color):
    ellipse(c, x, y, 3.4, 2.4)
    fill_stroke(c, color)


def hat(c, base_l, base_r, tip, droop=0.0):
    """Gorro rojo: de la base (izquierda, derecha) a la punta con pompón."""
    (lx, ly), (rx, ry), (tx, ty) = base_l, base_r, tip
    c.move_to(lx, ly)
    c.curve_to(lx + 1, ly - 6, tx + 4, ty + 2 + droop, tx, ty)
    c.curve_to(tx + 6, ty + 4 + droop, rx - 1, ry - 7, rx, ry)
    c.close_path()
    c.set_source_rgb(*RED)
    c.fill_preserve()
    c.set_source_rgb(*RED_DARK)
    c.set_line_width(0.8)
    c.stroke()
    # Ribete blanco y pompón.
    c.set_line_width(3.2)
    c.set_source_rgb(*LINE)
    c.move_to(lx - 0.5, ly + 0.3)
    c.line_to(rx + 0.5, ry + 0.3)
    c.stroke()
    c.set_line_width(2.4)
    c.set_source_rgb(*WHITE)
    c.move_to(lx - 0.5, ly + 0.3)
    c.line_to(rx + 0.5, ry + 0.3)
    c.stroke()
    ellipse(c, tx, ty, 2.6, 2.6)
    fill_stroke(c, WHITE, LINE, 0.7)


def side_head(c, x, y):
    """Cabeza de perfil mirando a la derecha."""
    ellipse(c, x, y, 7.6, 7.2)
    fill_stroke(c, FUR)
    # Cara rosada (los gorilas albinos la tienen así) y hocico.
    ellipse(c, x + 3.6, y + 1.6, 4.6, 4.4, -0.2)
    fill_stroke(c, SKIN, SKIN_DARK, 0.7)
    ellipse(c, x + 6.4, y + 3.4, 2.6, 2.2)
    fill_stroke(c, SKIN, SKIN_DARK, 0.6)
    # Ceja, ojo azul y fosa nasal.
    c.set_source_rgb(*SKIN_DARK)
    c.set_line_width(1.1)
    c.move_to(x + 1.8, y - 1.6)
    c.curve_to(x + 3.5, y - 2.8, x + 5.5, y - 2.8, x + 6.8, y - 1.4)
    c.stroke()
    ellipse(c, x + 4.4, y + 0.2, 1.1, 1.2)
    c.set_source_rgb(*EYE)
    c.fill()
    ellipse(c, x + 4.7, y - 0.1, 0.35, 0.35)
    c.set_source_rgb(*WHITE)
    c.fill()
    ellipse(c, x + 7.6, y + 3.0, 0.5, 0.4)
    c.set_source_rgb(*SKIN_DARK)
    c.fill()
    # Sonrisa traviesa.
    c.set_line_width(0.7)
    c.move_to(x + 5.0, y + 5.2)
    c.curve_to(x + 6.0, y + 6.0, x + 7.4, y + 5.8, x + 8.0, y + 4.8)
    c.stroke()
    hat(c, (x - 6.0, y - 3.4), (x + 4.4, y - 6.6), (x - 9.0, y - 13.0), droop=1.0)


def front_head(c, x, y, blink=False):
    """Cabeza mirando al frente."""
    ellipse(c, x, y, 8.2, 7.6)
    fill_stroke(c, FUR)
    ellipse(c, x, y + 1.6, 5.8, 5.0)
    fill_stroke(c, SKIN, SKIN_DARK, 0.7)
    ellipse(c, x, y + 3.6, 3.6, 2.4)
    fill_stroke(c, SKIN, SKIN_DARK, 0.6)
    c.set_source_rgb(*SKIN_DARK)
    c.set_line_width(1.0)
    c.move_to(x - 4.6, y - 1.4)
    c.curve_to(x - 2.5, y - 2.8, x - 0.6, y - 2.4, x, y - 1.2)
    c.curve_to(x + 0.6, y - 2.4, x + 2.5, y - 2.8, x + 4.6, y - 1.4)
    c.stroke()
    for ex in (-2.3, 2.3):
        if blink:
            c.set_source_rgb(*SKIN_DARK)
            c.set_line_width(0.8)
            c.move_to(x + ex - 1, y + 0.4)
            c.line_to(x + ex + 1, y + 0.4)
            c.stroke()
        else:
            ellipse(c, x + ex, y + 0.3, 1.1, 1.25)
            c.set_source_rgb(*EYE)
            c.fill()
            ellipse(c, x + ex + 0.35, y - 0.05, 0.35, 0.35)
            c.set_source_rgb(*WHITE)
            c.fill()
    for nx in (-0.9, 0.9):
        ellipse(c, x + nx, y + 3.1, 0.55, 0.4)
        c.set_source_rgb(*SKIN_DARK)
        c.fill()
    c.set_line_width(0.7)
    c.move_to(x - 2.4, y + 5.2)
    c.curve_to(x - 1, y + 6.4, x + 1, y + 6.4, x + 2.4, y + 5.2)
    c.stroke()
    hat(c, (x - 7.6, y - 4.0), (x + 7.0, y - 5.0), (x + 10.5, y - 12.5), droop=-1.0)


def walk_frame(i, n=6):
    s, c = surface()
    t = 2 * math.pi * i / n
    bob = abs(math.sin(t)) * 0.9
    ground = 48.5
    sh = (37.0, 21.0 - bob)       # hombro alto: brazos largos
    hip = (14.0, 34.0 - bob)      # cadera baja: piernas cortas y dobladas
    # Extremidades del lado lejano (más oscuras, detrás del cuerpo).
    far_arm = (sh[0] - 1 - 6.0 * math.sin(t), ground)
    far_leg = (hip[0] + 2 + 4.0 * math.sin(t + 0.6), ground)
    limb(c, (sh[0] - 1, sh[1]), (far_arm[0], far_arm[1] - 2), 5.8, FUR_FAR)
    knuckle(c, far_arm[0] + 1, far_arm[1] - 1.2, FUR_FAR)
    knee = (hip[0] + 6, hip[1] + 6)
    limb(c, (hip[0] + 1, hip[1]), (knee[0] + 1, knee[1]), 6.0, FUR_FAR)
    limb(c, (knee[0] + 1, knee[1]), (far_leg[0], far_leg[1] - 1.5), 5.2, FUR_FAR)
    ellipse(c, far_leg[0] - 0.5, far_leg[1] - 1.2, 3.4, 1.8)
    fill_stroke(c, FUR_FAR)
    # Cuerpo: espalda que sube hacia unos hombros anchos, grupa baja.
    c.move_to(7, 36 - bob)
    c.curve_to(5, 27 - bob, 18, 13 - bob, 33, 11 - bob)
    c.curve_to(43, 10 - bob, 46, 22 - bob, 42, 29 - bob)
    c.curve_to(36, 37 - bob, 20, 42 - bob, 7, 36 - bob)
    c.close_path()
    fill_stroke(c, FUR)
    c.set_source_rgb(*FUR_FAR)
    c.set_line_width(0.6)
    for k in range(4):
        x = 13 + k * 6
        y = 22 - k * 2.2 - bob
        c.move_to(x, y)
        c.line_to(x + 2, y + 2)
        c.stroke()
    # Lado cercano: pierna doblada y brazo largo hasta los nudillos.
    near_leg = (hip[0] + 2 - 4.0 * math.sin(t + 0.6), ground)
    limb(c, hip, knee, 6.4, FUR)
    limb(c, knee, (near_leg[0], near_leg[1] - 1.5), 5.6, FUR)
    ellipse(c, near_leg[0] - 0.5, near_leg[1] - 1.2, 3.6, 1.9)
    fill_stroke(c, FUR)
    near_arm = (sh[0] + 6.0 * math.sin(t), ground)
    limb(c, sh, (near_arm[0], near_arm[1] - 2), 6.4, FUR)
    knuckle(c, near_arm[0] + 1, near_arm[1] - 1.2, FUR)
    side_head(c, 46.0, 23.0 - bob)
    return s


def sit_body(c, breathe=0.0):
    # Piernas y pies delante.
    for fx in (21.5, 36.5):
        ellipse(c, fx, 46.5, 4.6, 2.6)
        fill_stroke(c, FUR)
        ellipse(c, fx, 47.2, 2.6, 1.2)
        c.set_source_rgb(*SKIN)
        c.fill()
    # Cuerpo en forma de pera.
    c.move_to(29, 18)
    c.curve_to(41 + breathe, 18, 44 + breathe, 34, 41 + breathe, 42)
    c.curve_to(37, 47, 21, 47, 17 - breathe, 42)
    c.curve_to(14 - breathe, 34, 17 - breathe, 18, 29, 18)
    c.close_path()
    fill_stroke(c, FUR)
    # Barriga rosada.
    ellipse(c, 29, 36, 5.6 + breathe * 0.5, 6.2)
    c.set_source_rgba(*SKIN, 0.75)
    c.fill()


def left_arm_down(c):
    limb(c, (19, 25), (15, 43), 5.6, FUR)
    knuckle(c, 15.5, 45, FUR)


def sit_frame(i):
    s, c = surface()
    breathe = 0.6 if i == 1 else 0.0
    sit_body(c, breathe)
    left_arm_down(c)
    limb(c, (39, 25), (43, 43), 5.6, FUR)
    knuckle(c, 42.5, 45, FUR)
    front_head(c, 29, 14.5 + breathe * 0.3, blink=False)
    return s


def wave_frame(i):
    s, c = surface()
    sit_body(c)
    left_arm_down(c)
    # Brazo derecho en alto, la mano va y viene.
    ang = [-0.35, 0.05, 0.4, 0.05][i]
    sx, sy = 39.5, 25.0
    ex, ey = sx + 7, sy - 8
    hx, hy = ex + math.sin(ang) * 7, ey - math.cos(ang) * 7
    limb(c, (sx, sy), (ex, ey), 5.4, FUR)
    limb(c, (ex, ey), (hx, hy), 5.0, FUR)
    ellipse(c, hx, hy - 0.6, 3.0, 3.3, ang)
    fill_stroke(c, SKIN, SKIN_DARK, 0.7)
    front_head(c, 29, 14.5, blink=(i == 2))
    return s


def main():
    frames = {}
    for i in range(6):
        frames[f"copito_walk_{i}"] = walk_frame(i)
    for i in range(2):
        frames[f"copito_sit_{i}"] = sit_frame(i)
    for i in range(4):
        frames[f"copito_wave_{i}"] = wave_frame(i)
    for name, surf in frames.items():
        surf.write_to_png(os.path.join(OUT, name + ".png"))
    print(f"{len(frames)} fotogramas en {OUT}")


if __name__ == "__main__":
    main()
