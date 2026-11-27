#!/usr/bin/env python3
"""Contrast check for the app's colours (WCAG 2.1 ratio; text needs 4.5:1).
Every state, category and text colour against the background, the card and
the state's own tinted pill, in both looks. Keep in step with Views/Theme.swift.
    python3 Tools/contrast/check.py
"""
import sys

LOOKS = {
    "light": {"background": 0xF2F2F7, "card": 0xFFFFFF},
    "dark":  {"background": 0x000000, "card": 0x1C1C1E},
}
# name: (light, dark)
COLOURS = {
    "typical (aligned)":        (0x087A4B, 0x00E676),
    "measure again (adjusting)": (0x945500, 0xFFB300),
    "worth discussing (attention)": (0xB93C0B, 0xFB923C),
    "couldn't check (unmeasured)": (0x636366, 0xAEAEB2),
    "delete (destructive)":     (0xB42318, 0xFF7B7B),
    "accent / shape signs":     (0x0D6E84, 0x4FB3C4),
    "colour signs (indigo)":    (0x5856D6, 0x8E8CF8),
    "circulation (pink)":       (0xC2185B, 0xFF6B8E),
    "text":                     (0x000000, 0xF8FAFC),
    "secondary text":           (0x636366, 0xAEAEB2),
}
PILLS = {"typical (aligned)", "measure again (adjusting)", "worth discussing (attention)", "couldn't check (unmeasured)"}
PILL_ALPHA = {"light": 0.12, "dark": 0.18}

def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

def lum(hex_):
    r, g, b = (hex_ >> 16) & 255, (hex_ >> 8) & 255, hex_ & 255
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)

def ratio(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)

def mix(fg, bg, alpha):
    out = 0
    for shift in (16, 8, 0):
        f, b = (fg >> shift) & 255, (bg >> shift) & 255
        out |= round(f * alpha + b * (1 - alpha)) << shift
    return out

failures = 0
for look, surfaces in LOOKS.items():
    print(f"== {look}")
    for name, (light, dark) in COLOURS.items():
        fg = light if look == "light" else dark
        checks = [(s, ratio(fg, c)) for s, c in surfaces.items()]
        if name in PILLS:
            checks.append(("own pill", ratio(fg, mix(fg, surfaces["card"], PILL_ALPHA[look]))))
        worst = min(r for _, r in checks)
        ok = worst >= 4.5
        failures += 0 if ok else 1
        print(f"  {'ok  ' if ok else 'FAIL'} {name:32s} " + "  ".join(f"{s} {r:4.2f}" for s, r in checks))
print("ALL PASS" if failures == 0 else f"{failures} FAIL")
sys.exit(1 if failures else 0)
