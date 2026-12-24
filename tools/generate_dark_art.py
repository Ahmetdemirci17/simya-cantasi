#!/usr/bin/env python3
"""
Dark Victorian Gothic 2D Sprite Sheet & Atmospheric Illustration Generator
for "Simya Çantası — Kara İmbik".

Uses Playwright Chromium to rasterize richly detailed SVG artwork with:
- Obsidian ink outlines (#0D0C0F) & etched cross-hatching
- feTurbulence stone/parchment/glass grain filters
- Tarnished brass filigree (#C49B54), worn leather (#2B1F1B), bone parchment (#E6D9C2)
- Element-specific chiaroscuro radial lighting & caustic liquid highlights
- True 4-frame animated horizontal sprite sheets (1024x256 = 4 x 256x256)

Outputs:
- assets/images/item_<id>.png (12 items, 1024x256)
- assets/images/char_<id>.png (13 characters, 1024x256)
- assets/images/dungeon_bg.png (900x520)
- assets/images/menu_cover.png (960x600)
- assets/images/app_icon.png (512x512) + Android mipmaps + Web icons
- Contact sheets in conversation scratch folder for visual QA
"""

import io
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw
from playwright.sync_api import sync_playwright

PROJECT_DIR = Path("/home/antigravity/simya_cantasi")
OUT_IMG = PROJECT_DIR / "assets" / "images"
ARTIFACT_DIR = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/a5a5eb6c-85c9-49e1-bf72-9c9a1c3c44ae"
)
SCRATCH_DIR = ARTIFACT_DIR / "scratch"
OUT_IMG.mkdir(parents=True, exist_ok=True)
SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

# ---------------------------------------------------------------------------
# Color Palette ("Karanlık Gravür & Mum Işığı" — no neon purple!)
# ---------------------------------------------------------------------------
INK = "#0D0C0F"
SLATE = "#19181E"
SLATE_MID = "#28262E"
LEATHER = "#2B1F1B"
BRASS = "#C49B54"
BRASS_DARK = "#6F5327"
BRASS_HI = "#F0D594"
BONE = "#E6D9C2"
BONE_DARK = "#A8967B"

ELEM_COLORS = {
    "ember": ("#E06528", "#FFAF4D", "#6E230B"),
    "frost": ("#7DC2D6", "#D8F6FF", "#214D61"),
    "venom": ("#74B33D", "#C3F073", "#244714"),
    "volt": ("#E5B53A", "#FFF1A8", "#6B4E0E"),
    "blood": ("#B52B3B", "#FF6B78", "#4A0E17"),
    "void": ("#3E8273", "#8AE0C8", "#15362F"),
    "water": ("#3A8FD6", "#AEE0FF", "#123659"),
    "oil": ("#8E5B32", "#DBA76C", "#2E1A0C"),
}

COMMON_DEFS = f"""
  <defs>
    <filter id="glow" x="-40%" y="-40%" width="180%" height="180%">
      <feGaussianBlur stdDeviation="5" result="b"/>
      <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
    <filter id="softGlow" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="11" result="b"/>
      <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
    <filter id="paperGrain" x="0%" y="0%" width="100%" height="100%">
      <feTurbulence type="fractalNoise" baseFrequency="0.65" numOctaves="3" seed="7" result="n"/>
      <feColorMatrix type="matrix" values="0 0 0 0 0.08  0 0 0 0 0.07  0 0 0 0 0.06  0 0 0 0.14 0"/>
      <feComposite operator="atop" in2="SourceGraphic"/>
    </filter>
    <filter id="stoneTex" x="0%" y="0%" width="100%" height="100%">
      <feTurbulence type="fractalNoise" baseFrequency="0.045 0.08" numOctaves="4" seed="19" result="t"/>
      <feColorMatrix type="matrix" values="0 0 0 0 0.18  0 0 0 0 0.16  0 0 0 0 0.18  0 0 0 0.28 0"/>
      <feComposite operator="in" in2="SourceGraphic" result="mask"/>
      <feBlend mode="overlay" in="SourceGraphic" in2="mask"/>
    </filter>
    <linearGradient id="brassGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="{BRASS_HI}"/>
      <stop offset="45%" stop-color="{BRASS}"/>
      <stop offset="100%" stop-color="{BRASS_DARK}"/>
    </linearGradient>
    <linearGradient id="brassV" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="{BRASS_HI}"/>
      <stop offset="50%" stop-color="{BRASS}"/>
      <stop offset="100%" stop-color="#4A3416"/>
    </linearGradient>
    <linearGradient id="ironGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#696A75"/>
      <stop offset="45%" stop-color="#3A3B45"/>
      <stop offset="100%" stop-color="#191920"/>
    </linearGradient>
    <linearGradient id="cloakGrad" x1="0" y1="0" x2="0.2" y2="1">
      <stop offset="0%" stop-color="#322C2A"/>
      <stop offset="55%" stop-color="#1E1A1C"/>
      <stop offset="100%" stop-color="#110F12"/>
    </linearGradient>
    <linearGradient id="glassTint" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.34"/>
      <stop offset="18%" stop-color="#E6F2F5" stop-opacity="0.08"/>
      <stop offset="72%" stop-color="#0D0C0F" stop-opacity="0.22"/>
      <stop offset="100%" stop-color="#B0C6CF" stop-opacity="0.26"/>
    </linearGradient>
    <linearGradient id="corkGrad" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#9A714C"/>
      <stop offset="50%" stop-color="#714D30"/>
      <stop offset="100%" stop-color="#422A18"/>
    </linearGradient>
    <pattern id="hatch" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(35)">
      <line x1="0" y1="0" x2="0" y2="8" stroke="{INK}" stroke-opacity="0.32" stroke-width="1.3"/>
    </pattern>
    <pattern id="crossHatch" width="9" height="9" patternUnits="userSpaceOnUse">
      <path d="M0,9 L9,0 M0,0 L9,9" stroke="{INK}" stroke-opacity="0.24" stroke-width="1.1"/>
    </pattern>
"""

def elem_grad_defs(key, main, hi, dark):
    return f"""
    <radialGradient id="lg_{key}" cx="42%" cy="38%" r="62%">
      <stop offset="0%" stop-color="{hi}"/>
      <stop offset="48%" stop-color="{main}"/>
      <stop offset="100%" stop-color="{dark}"/>
    </radialGradient>
    <radialGradient id="aura_{key}" cx="50%" cy="52%" r="48%">
      <stop offset="0%" stop-color="{hi}" stop-opacity="0.46"/>
      <stop offset="55%" stop-color="{main}" stop-opacity="0.16"/>
      <stop offset="100%" stop-color="{main}" stop-opacity="0"/>
    </radialGradient>
    """

ALL_ELEM_DEFS = "\n".join(elem_grad_defs(k, *v) for k, v in ELEM_COLORS.items())

def wrap_svg(w, h, inner, extra_defs=""):
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">
{COMMON_DEFS}
{ALL_ELEM_DEFS}
{extra_defs}
</defs>
{inner}
</svg>"""

# ---------------------------------------------------------------------------
# Helper snippets for bubbles, glass highlights, runes, sparks
# ---------------------------------------------------------------------------
def bubbles(cx, cy, rx, ry, color, hi, phase, count=5):
    parts = []
    for i in range(count):
        ang = i * 2.1 + 0.3
        bx = cx + math.sin(ang + phase * 0.4) * rx * 0.7
        t = ((i / count) + phase * 0.25) % 1.0
        by = cy + ry - t * (ry * 2.1)
        r = 4.0 + (i % 3) * 2.4
        op = math.sin(t * math.pi) * 0.85
        parts.append(f'<circle cx="{bx:.1f}" cy="{by:.1f}" r="{r:.1f}" fill="{hi}" fill-opacity="{op:.2f}" stroke="{INK}" stroke-opacity="{op*0.5:.2f}" stroke-width="1"/>')
    return "\n".join(parts)

def hatch_overlay(path_d):
    return f'<path d="{path_d}" fill="url(#hatch)" opacity="0.7"/>'

def wax_seal(cx, cy, color="#8F222A", r=14):
    return f"""
    <g transform="translate({cx},{cy})">
      <circle r="{r}" fill="{color}" stroke="{INK}" stroke-width="2.5"/>
      <circle r="{r-4}" fill="none" stroke="{BRASS_HI}" stroke-opacity="0.55" stroke-width="1.3"/>
      <path d="M-4,-2 L0,-6 L4,-2 L2,5 L-2,5 Z" fill="{BRASS_HI}" opacity="0.7"/>
    </g>"""

def brass_ring(cx, cy, rx, ry=8):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>'

# ---------------------------------------------------------------------------
# 12 Dark Gothic Alchemy Items (4 animated frames each)
# ---------------------------------------------------------------------------
def render_item(item_id, f):
    p = f / 4.0
    bob = math.sin(p * math.tau) * 3.5
    pulse = 0.82 + 0.18 * math.sin(p * math.tau)
    twinkle = math.sin(p * math.tau + 1.0)

    def body_shell(elem_key, content):
        m, h, d = ELEM_COLORS[elem_key]
        return f"""
        <ellipse cx="128" cy="140" rx="88" ry="86" fill="url(#aura_{elem_key})" opacity="{pulse:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          {content}
        </g>"""

    if item_id == "ember_flask":
        m, h, d = ELEM_COLORS["ember"]
        flame_h = 26 + 8 * math.sin(p * math.tau * 2)
        c = f"""
        <!-- Brass shoulder chains -->
        <path d="M84,114 C72,140 72,188 102,216 M172,114 C184,140 184,188 154,216" fill="none" stroke="url(#brassGrad)" stroke-width="5" stroke-linecap="round"/>
        <!-- Round alembic bulb -->
        <path d="M108,58 L148,58 L145,98 C180,112 198,146 190,180 C182,214 156,228 128,228 C100,228 74,214 66,180 C58,146 76,112 111,98 Z" fill="#1F1B1D" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Molten ember liquid -->
        <path d="M77,154 C96,144 114,160 128,150 C144,140 162,158 179,150 C186,178 178,214 128,220 C78,214 70,178 77,154 Z" fill="url(#lg_ember)"/>
        {bubbles(128, 178, 34, 24, m, h, p, 5)}
        <!-- Inner glowing coal core -->
        <path d="M128,{140 - flame_h*0.4:.1f} C146,162 152,184 128,200 C104,184 110,162 128,{140 - flame_h*0.4:.1f} Z" fill="{h}" filter="url(#glow)" opacity="0.88"/>
        <path d="M108,58 L148,58 L145,98 C180,112 198,146 190,180 C182,214 156,228 128,228 C100,228 74,214 66,180 C58,146 76,112 111,98 Z" fill="url(#glassTint)"/>
        {hatch_overlay("M148,108 C178,125 188,162 178,194 C170,214 152,222 138,224 L152,165 Z")}
        <!-- Glass crescent highlight -->
        <path d="M88,132 C80,154 80,178 96,198" fill="none" stroke="#FFF4DC" stroke-opacity="0.72" stroke-width="6" stroke-linecap="round"/>
        <circle cx="94" cy="122" r="4" fill="#FFF8EA" opacity="0.9"/>
        <!-- Neck brass cage & cork -->
        <rect x="111" y="34" width="34" height="28" rx="6" fill="url(#corkGrad)" stroke="{INK}" stroke-width="5"/>
        {brass_ring(128, 62, 24, 7)}
        {brass_ring(128, 94, 21, 6)}
        <!-- Floating sparks -->
        <circle cx="{92 + twinkle*8:.1f}" cy="{64 - p*22:.1f}" r="3.5" fill="{h}" filter="url(#glow)"/>
        <circle cx="{168 - twinkle*6:.1f}" cy="{82 - ((p+0.5)%1)*28:.1f}" r="3" fill="{m}" filter="url(#glow)"/>
        {wax_seal(128, 102, "#A63218", 12)}
        """
        return wrap_svg(256, 256, body_shell("ember", c))

    if item_id == "sulfur_jar":
        m, h, d = ELEM_COLORS["ember"]
        c = f"""
        <!-- Heavy apothecary wide jar -->
        <rect x="64" y="88" width="128" height="134" rx="22" fill="#1E1814" stroke="{INK}" stroke-width="6"/>
        <!-- Sulfur molten crystals & sand -->
        <path d="M72,148 Q100,136 128,148 T184,146 L184,198 Q184,214 168,214 L88,214 Q72,214 72,198 Z" fill="url(#lg_ember)"/>
        <!-- Sharp sulfur crystal shards inside -->
        <polygon points="90,206 102,152 118,204" fill="#F0B538" stroke="{INK}" stroke-width="3"/>
        <polygon points="118,208 136,138 156,208" fill="#FFD66B" stroke="{INK}" stroke-width="3" opacity="0.92"/>
        <polygon points="148,206 164,158 176,204" fill="#D97C26" stroke="{INK}" stroke-width="3"/>
        {bubbles(128, 160, 40, 20, m, h, p, 4)}
        <rect x="64" y="88" width="128" height="134" rx="22" fill="url(#glassTint)"/>
        <!-- Brass corner bands & rivets -->
        <rect x="62" y="188" width="132" height="16" rx="4" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <circle cx="80" cy="196" r="3" fill="{INK}"/><circle cx="176" cy="196" r="3" fill="{INK}"/>
        <!-- Ornate metal lid -->
        <rect x="74" y="54" width="108" height="36" rx="8" fill="url(#ironGrad)" stroke="{INK}" stroke-width="5"/>
        <rect x="70" y="78" width="116" height="14" rx="5" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <path d="M108,54 C108,32 148,32 148,54" fill="none" stroke="url(#brassGrad)" stroke-width="8"/>
        <!-- Parched danger label -->
        <rect x="92" y="110" width="72" height="32" rx="3" fill="{BONE}" stroke="{INK}" stroke-width="3"/>
        <path d="M128,116 L138,136 L118,136 Z" fill="#A63218" stroke="{INK}" stroke-width="1.8"/>
        <circle cx="128" cy="131" r="2.2" fill="{BONE}"/>
        <path d="M80,104 L80,180" stroke="#FFF4DC" stroke-opacity="0.58" stroke-width="6" stroke-linecap="round"/>
        <!-- Steam vent puff -->
        <ellipse cx="{128 + math.sin(p*math.tau)*6:.1f}" cy="{32 - p*14:.1f}" rx="{10+p*8:.1f}" ry="{6+p*4:.1f}" fill="#FFCF70" opacity="{0.6*(1-p):.2f}" filter="url(#glow)"/>
        """
        return wrap_svg(256, 256, body_shell("ember", c))

    if item_id == "frost_vial":
        m, h, d = ELEM_COLORS["frost"]
        c = f"""
        <!-- Diamond gothic cryovessel -->
        <polygon points="128,226 62,158 96,94 160,94 194,158" fill="#13222B" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Frosted liquid inside -->
        <polygon points="128,218 72,160 92,126 164,126 184,160" fill="url(#lg_frost)"/>
        <!-- Ice crystal starburst center -->
        <g transform="translate(128,162) rotate({p*90:.1f})" stroke="{h}" stroke-width="3.5" stroke-linecap="round" filter="url(#glow)">
          <line x1="0" y1="-26" x2="0" y2="26"/>
          <line x1="-22" y1="-13" x2="22" y2="13"/>
          <line x1="-22" y1="13" x2="22" y2="-13"/>
          <circle r="7" fill="#FFFFFF" stroke="{INK}" stroke-width="2"/>
        </g>
        {bubbles(128, 166, 28, 22, m, h, p, 4)}
        <polygon points="128,226 62,158 96,94 160,94 194,158" fill="url(#glassTint)"/>
        <!-- Facet lines -->
        <path d="M96,94 L128,226 M160,94 L128,226 M62,158 L194,158" stroke="#E0F8FF" stroke-opacity="0.28" stroke-width="2.5"/>
        <!-- Ornate frost spikes on shoulders -->
        <polygon points="62,158 40,144 68,140" fill="{h}" stroke="{INK}" stroke-width="3"/>
        <polygon points="194,158 216,144 188,140" fill="{h}" stroke="{INK}" stroke-width="3"/>
        <!-- Neck & crystal stopper -->
        <rect x="108" y="64" width="40" height="32" rx="4" fill="#1C303D" stroke="{INK}" stroke-width="5"/>
        <polygon points="128,20 148,50 138,68 118,68 108,50" fill="{h}" stroke="{INK}" stroke-width="4"/>
        {brass_ring(128, 92, 34, 7)}
        <path d="M100,104 L74,156" stroke="#FFFFFF" stroke-opacity="0.72" stroke-width="5" stroke-linecap="round"/>
        """
        return wrap_svg(256, 256, body_shell("frost", c))

    if item_id == "glacier_chalice":
        m, h, d = ELEM_COLORS["frost"]
        c = f"""
        <!-- Gothic brass pedestal -->
        <path d="M88,218 L168,218 L152,196 L140,162 L116,162 L104,196 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
        {brass_ring(128, 166, 22, 7)}
        <ellipse cx="128" cy="218" rx="44" ry="10" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <!-- Ornate goblet cup -->
        <path d="M62,76 C62,140 90,168 128,168 C166,168 194,140 194,76 Z" fill="#192A36" stroke="{INK}" stroke-width="6"/>
        <!-- Frozen overflowing rim -->
        <ellipse cx="128" cy="76" rx="66" ry="16" fill="url(#lg_frost)" stroke="{INK}" stroke-width="5"/>
        <!-- Icicles hanging over rim -->
        <path d="M74,80 L80,118 L90,82 L100,128 L112,84 L126,112 L138,84 L152,134 L164,82 L176,114 L182,80 Z" fill="{h}" opacity="0.92" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
        <!-- Levitating frost shard -->
        <g transform="translate(128,{46 + math.sin(p*math.tau)*5:.1f})">
          <polygon points="0,-24 14,0 0,20 -14,0" fill="#E8FAFF" stroke="{INK}" stroke-width="3.5" filter="url(#glow)"/>
          <polygon points="0,-18 6,0 0,14 -4,0" fill="{m}"/>
        </g>
        <!-- Brass filigree wings on cup -->
        <path d="M64,102 C38,94 34,132 70,138" fill="none" stroke="url(#brassGrad)" stroke-width="7" stroke-linecap="round"/>
        <path d="M192,102 C218,94 222,132 186,138" fill="none" stroke="url(#brassGrad)" stroke-width="7" stroke-linecap="round"/>
        <path d="M84,100 C84,132 98,150 112,156" fill="none" stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="4" stroke-linecap="round"/>
        """
        return wrap_svg(256, 256, body_shell("frost", c))

    if item_id == "venom_extract":
        m, h, d = ELEM_COLORS["venom"]
        drip_y = 148 + (p * 34)
        c = f"""
        <!-- Curved serpentine teardrop flask -->
        <path d="M114,50 L142,50 L140,86 C168,108 194,142 188,180 C182,212 158,228 128,228 C98,228 74,212 68,180 C62,142 88,108 116,86 Z" fill="#131C11" stroke="{INK}" stroke-width="6"/>
        <!-- Acid venom liquid -->
        <path d="M76,146 Q104,162 128,142 T180,148 C186,184 172,216 128,220 C84,216 70,184 76,146 Z" fill="url(#lg_venom)"/>
        {bubbles(128, 174, 34, 24, m, h, p, 6)}
        <path d="M114,50 L142,50 L140,86 C168,108 194,142 188,180 C182,212 158,228 128,228 C98,228 74,212 68,180 C62,142 88,108 116,86 Z" fill="url(#glassTint)"/>
        <!-- Coiled brass viper silhouette wrapping flask -->
        <path d="M174,176 C192,158 184,126 154,116 C126,106 76,118 82,144 C86,162 114,166 128,158" fill="none" stroke="url(#brassGrad)" stroke-width="9" stroke-linecap="round"/>
        <path d="M174,176 C192,158 184,126 154,116 C126,106 76,118 82,144 C86,162 114,166 128,158" fill="none" stroke="{INK}" stroke-width="2" stroke-dasharray="4 6"/>
        <!-- Viper head -->
        <polygon points="122,152 146,148 152,160 134,168" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
        <circle cx="138" cy="155" r="2.5" fill="#C92E2E"/>
        <!-- Animated dripping venom droplet on side -->
        <path d="M148,162 Q154,{drip_y:.1f} 148,{drip_y+12:.1f} Q142,{drip_y:.1f} 148,162 Z" fill="{h}" opacity="{1-p*0.7:.2f}" filter="url(#glow)"/>
        <rect x="114" y="28" width="28" height="24" rx="5" fill="url(#corkGrad)" stroke="{INK}" stroke-width="4.5"/>
        {brass_ring(128, 54, 22, 6)}
        <path d="M90,126 C80,146 78,176 92,198" fill="none" stroke="#E7FFD1" stroke-opacity="0.65" stroke-width="5" stroke-linecap="round"/>
        """
        return wrap_svg(256, 256, body_shell("venom", c))

    if item_id == "dark_mushroom":
        m, h, d = ELEM_COLORS["venom"]
        c = f"""
        <!-- Soil & brass base dish -->
        <ellipse cx="128" cy="212" rx="74" ry="18" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <ellipse cx="128" cy="206" rx="60" ry="12" fill="#211A14" stroke="{INK}" stroke-width="3"/>
        <!-- Main crooked gothic mushroom stem -->
        <path d="M110,206 C108,168 102,138 112,108 L148,108 C144,142 156,172 150,206 Z" fill="{BONE}" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
        <path d="M132,110 C132,146 140,176 138,205 L150,206 C156,172 144,142 148,108 Z" fill="{BONE_DARK}" opacity="0.7"/>
        <!-- Mini side toadstool -->
        <path d="M84,206 C84,188 78,176 84,166 L96,166 C94,178 98,190 96,206 Z" fill="{BONE_DARK}" stroke="{INK}" stroke-width="4"/>
        <path d="M62,170 C62,146 118,146 118,170 Q90,178 62,170 Z" fill="url(#lg_venom)" stroke="{INK}" stroke-width="4"/>
        <!-- Giant eerie luminous cap -->
        <path d="M44,114 C46,56 90,34 128,34 C166,34 210,56 212,114 Q128,136 44,114 Z" fill="#1F2E1A" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Glowing underside gills -->
        <ellipse cx="128" cy="116" rx="76" ry="14" fill="url(#lg_venom)" stroke="{INK}" stroke-width="4"/>
        <path d="M68,116 L128,108 L188,116 M88,122 L128,108 L168,122" stroke="{INK}" stroke-width="2" opacity="0.6"/>
        <!-- Luminescent cap spots -->
        <ellipse cx="96" cy="76" rx="14" ry="10" fill="{h}" opacity="{0.75 + 0.25*twinkle:.2f}" filter="url(#glow)"/>
        <ellipse cx="146" cy="64" rx="18" ry="12" fill="{h}" opacity="{0.75 - 0.2*twinkle:.2f}" filter="url(#glow)"/>
        <ellipse cx="176" cy="92" rx="11" ry="8" fill="{m}" filter="url(#glow)"/>
        <ellipse cx="78" cy="100" rx="8" ry="6" fill="{m}" filter="url(#glow)"/>
        <ellipse cx="124" cy="94" rx="9" ry="7" fill="{h}" filter="url(#glow)"/>
        {hatch_overlay("M158,48 C192,62 206,88 208,112 L152,118 Z")}
        <!-- Floating toxic spores -->
        <circle cx="{68 + twinkle*10:.1f}" cy="{52 - p*24:.1f}" r="4" fill="{h}" opacity="{1-p:.2f}" filter="url(#glow)"/>
        <circle cx="{184 - twinkle*8:.1f}" cy="{64 - ((p+0.4)%1)*26:.1f}" r="3.5" fill="{h}" opacity="{0.9*((1-((p+0.4)%1))):.2f}" filter="url(#glow)"/>
        """
        return wrap_svg(256, 256, body_shell("venom", c))

    if item_id == "volt_coil":
        m, h, d = ELEM_COLORS["volt"]
        arc_x = math.sin(p * math.tau * 2) * 14
        c = f"""
        <!-- Heavy brass insulator pedestal -->
        <path d="M74,218 L182,218 L168,194 L88,194 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="5"/>
        <rect x="86" y="180" width="84" height="16" rx="4" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <!-- Copper Tesla winding core -->
        <rect x="102" y="88" width="52" height="94" rx="6" fill="#5A331E" stroke="{INK}" stroke-width="5"/>
        <path d="M98,104 L158,100 M98,118 L158,114 M98,132 L158,128 M98,146 L158,142 M98,160 L158,156 M98,174 L158,170" stroke="url(#brassGrad)" stroke-width="6.5" stroke-linecap="round"/>
        <!-- Outer protective copper cage rings -->
        {brass_ring(128, 92, 42, 10)}
        {brass_ring(128, 134, 48, 9)}
        <!-- Top brass discharge torus & glowing sphere -->
        <ellipse cx="128" cy="68" rx="40" ry="15" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <circle cx="128" cy="54" r="19" fill="url(#lg_volt)" stroke="{INK}" stroke-width="4" filter="url(#glow)"/>
        <circle cx="122" cy="48" r="6" fill="#FFFFFF" opacity="0.85"/>
        <!-- Jagged electric arcs animated across frames -->
        <path d="M128,36 L{104+arc_x:.1f},58 L{122-arc_x:.1f},74 L82,92" fill="none" stroke="{h}" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round" filter="url(#glow)"/>
        <path d="M128,36 L{152-arc_x:.1f},62 L{136+arc_x:.1f},82 L176,102" fill="none" stroke="#FFFFFF" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" filter="url(#glow)"/>
        <path d="M84,132 L{60+arc_x*0.5:.1f},116 L76,94" fill="none" stroke="{m}" stroke-width="3.5" filter="url(#glow)"/>
        """
        return wrap_svg(256, 256, body_shell("volt", c))

    if item_id == "storm_jar":
        m, h, d = ELEM_COLORS["volt"]
        bolt_off = (f % 2) * 14 - 7
        c = f"""
        <!-- Rounded bell storm jar -->
        <path d="M84,78 L172,78 C192,110 198,162 184,200 C176,218 158,224 128,224 C98,224 80,218 72,200 C58,162 64,110 84,78 Z" fill="#171A21" stroke="{INK}" stroke-width="6"/>
        <!-- Swirling dark storm clouds inside -->
        <ellipse cx="114" cy="116" rx="34" ry="20" fill="#323742"/>
        <ellipse cx="144" cy="122" rx="32" ry="18" fill="#2A2F3A"/>
        <ellipse cx="128" cy="108" rx="40" ry="18" fill="#444A58"/>
        <!-- Trapped blinding lightning bolt inside jar -->
        <path d="M128,118 L{108+bolt_off:.1f},152 L{136-bolt_off:.1f},154 L{114+bolt_off:.1f},202" fill="none" stroke="{m}" stroke-width="11" stroke-linecap="round" stroke-linejoin="round" filter="url(#softGlow)"/>
        <path d="M128,118 L{108+bolt_off:.1f},152 L{136-bolt_off:.1f},154 L{114+bolt_off:.1f},202" fill="none" stroke="#FFFFFF" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>
        <!-- Rain / charge flecks -->
        <circle cx="{94}" cy="{152 + p*36:.1f}" r="2.8" fill="{h}"/>
        <circle cx="{162}" cy="{140 + ((p+0.5)%1)*44:.1f}" r="2.8" fill="{h}"/>
        <path d="M84,78 L172,78 C192,110 198,162 184,200 C176,218 158,224 128,224 C98,224 80,218 72,200 C58,162 64,110 84,78 Z" fill="url(#glassTint)"/>
        <!-- Brass lightning-rod lid -->
        <rect x="78" y="54" width="100" height="26" rx="6" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <line x1="128" y1="54" x2="128" y2="20" stroke="url(#brassGrad)" stroke-width="8" stroke-linecap="round"/>
        <circle cx="128" cy="20" r="8" fill="{h}" stroke="{INK}" stroke-width="3" filter="url(#glow)"/>
        <rect x="70" y="198" width="116" height="18" rx="6" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <path d="M86,104 C74,132 72,164 82,190" fill="none" stroke="#FFF9DF" stroke-opacity="0.6" stroke-width="5" stroke-linecap="round"/>
        """
        return wrap_svg(256, 256, body_shell("volt", c))

    if item_id == "blood_nectar":
        m, h, d = ELEM_COLORS["blood"]
        c = f"""
        <!-- Heart-shaped gothic ruby ampoule -->
        <path d="M128,224 C68,186 50,140 62,102 C72,72 108,68 128,96 C148,68 184,72 194,102 C206,140 188,186 128,224 Z" fill="#210B10" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Glowing crimson honey nectar -->
        <path d="M68,128 C98,118 118,136 128,126 C142,116 164,132 188,128 C192,162 172,192 128,216 C84,192 64,162 68,128 Z" fill="url(#lg_blood)"/>
        {bubbles(128, 162, 32, 22, m, h, p, 5)}
        <!-- Inner golden-honey core glow -->
        <circle cx="128" cy="158" r="{20 + 4*twinkle:.1f}" fill="{h}" opacity="0.48" filter="url(#glow)"/>
        <path d="M128,224 C68,186 50,140 62,102 C72,72 108,68 128,96 C148,68 184,72 194,102 C206,140 188,186 128,224 Z" fill="url(#glassTint)"/>
        <!-- Ornate golden gothic rib cage cradle -->
        <path d="M74,142 C96,170 118,188 128,220 M182,142 C160,170 138,188 128,220" fill="none" stroke="url(#brassGrad)" stroke-width="5"/>
        <path d="M128,84 L128,36" stroke="url(#brassGrad)" stroke-width="10"/>
        <circle cx="128" cy="36" r="14" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4.5"/>
        <circle cx="128" cy="36" r="6" fill="{m}" filter="url(#glow)"/>
        {brass_ring(128, 86, 20, 6)}
        <path d="M78,108 C72,126 76,148 88,166" fill="none" stroke="#FFE5E8" stroke-opacity="0.7" stroke-width="5" stroke-linecap="round"/>
        """
        return wrap_svg(256, 256, body_shell("blood", c))

    if item_id == "leech_jar":
        m, h, d = ELEM_COLORS["blood"]
        wiggle = math.sin(p * math.tau) * 8
        c = f"""
        <!-- Cylindrical specimen apothecary jar -->
        <rect x="70" y="68" width="116" height="154" rx="18" fill="#1A0C10" stroke="{INK}" stroke-width="6"/>
        <rect x="78" y="102" width="100" height="112" rx="10" fill="url(#lg_blood)" opacity="0.88"/>
        <!-- Dark writhing alchemical leech silhouette inside -->
        <path d="M100,196 C{122+wiggle:.1f},176 {92-wiggle:.1f},146 {126+wiggle:.1f},128 C{146-wiggle:.1f},118 158,136 148,150" fill="none" stroke="#18080B" stroke-width="18" stroke-linecap="round"/>
        <path d="M100,196 C{122+wiggle:.1f},176 {92-wiggle:.1f},146 {126+wiggle:.1f},128 C{146-wiggle:.1f},118 158,136 148,150" fill="none" stroke="#6E1E2B" stroke-width="4" stroke-linecap="round" stroke-dasharray="6 10"/>
        <circle cx="149" cy="147" r="3" fill="{h}"/>
        {bubbles(128, 152, 32, 34, m, h, p, 5)}
        <rect x="70" y="68" width="116" height="154" rx="18" fill="url(#glassTint)"/>
        <!-- Iron riveted straps & wax seal -->
        <rect x="66" y="50" width="124" height="24" rx="6" fill="url(#ironGrad)" stroke="{INK}" stroke-width="5"/>
        <rect x="66" y="206" width="124" height="20" rx="6" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <rect x="66" y="96" width="124" height="10" rx="3" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
        <path d="M88,112 L88,194" stroke="#FFD6DB" stroke-opacity="0.58" stroke-width="5" stroke-linecap="round"/>
        {wax_seal(170, 80, "#8C1A28", 13)}
        """
        return wrap_svg(256, 256, body_shell("blood", c))

    if item_id == "void_ash":
        m, h, d = ELEM_COLORS["void"]
        wisp_x = math.sin(p * math.tau) * 10
        c = f"""
        <!-- Cinerary gothic brass urn -->
        <ellipse cx="128" cy="218" rx="46" ry="12" fill="url(#ironGrad)" stroke="{INK}" stroke-width="5"/>
        <path d="M98,216 L108,192 L148,192 L158,216 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <!-- Main sculpted ash vessel -->
        <path d="M104,90 C68,112 62,158 84,186 C96,198 112,200 128,200 C144,200 160,198 172,186 C194,158 188,112 152,90 Z" fill="#1C2424" stroke="{INK}" stroke-width="6"/>
        <!-- Swirling sea-jade spectral ash wisps escaping crack -->
        <path d="M128,150 C{92+wisp_x:.1f},116 {156-wisp_x:.1f},74 {124+wisp_x:.1f},28" fill="none" stroke="{m}" stroke-width="18" stroke-linecap="round" opacity="0.55" filter="url(#softGlow)"/>
        <path d="M128,150 C{152-wisp_x:.1f},110 {104+wisp_x:.1f},78 {134-wisp_x:.1f},36" fill="none" stroke="{h}" stroke-width="8" stroke-linecap="round" opacity="0.88" filter="url(#glow)"/>
        <!-- Ornate crescent skull-eye motif on urn -->
        <path d="M128,114 C150,118 164,138 158,158 C152,174 136,180 128,180 C120,180 104,174 98,158 C92,138 106,118 128,114 Z" fill="none" stroke="url(#brassGrad)" stroke-width="4"/>
        <circle cx="128" cy="148" r="14" fill="#0F1716" stroke="{h}" stroke-width="3" filter="url(#glow)"/>
        <circle cx="128" cy="148" r="5" fill="{h}"/>
        <!-- Ornate urn handles & collar -->
        <path d="M84,122 C52,118 52,158 84,162" fill="none" stroke="url(#brassGrad)" stroke-width="8" stroke-linecap="round"/>
        <path d="M172,122 C204,118 204,158 172,162" fill="none" stroke="url(#brassGrad)" stroke-width="8" stroke-linecap="round"/>
        {brass_ring(128, 88, 30, 8)}
        <circle cx="{106+wisp_x:.1f}" cy="{64 - p*22:.1f}" r="3.5" fill="{h}" filter="url(#glow)"/>
        """
        return wrap_svg(256, 256, body_shell("void", c))

    if item_id == "cistern_water":
        m, h, d = ELEM_COLORS["water"]
        wave = math.sin(p * math.tau) * 6.0
        c = f"""
        <!-- Rounded gothic cistern canteen wrapped in riveted brass harness -->
        <path d="M108,52 L148,52 L146,88 C184,102 204,136 196,176 C188,214 160,228 128,228 C96,228 68,214 60,176 C52,136 72,102 110,88 Z" fill="#131B24" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Deep swirling cistern water fill -->
        <path d="M68,142 Q98,{132+wave:.1f} 128,144 Q158,{156-wave:.1f} 188,140 C196,174 184,218 128,220 C72,218 60,174 68,142 Z" fill="url(#lg_water)"/>
        <path d="M74,145 Q102,{138+wave:.1f} 128,146 Q154,{154-wave:.1f} 182,143" fill="none" stroke="{h}" stroke-width="4" opacity="0.85"/>
        {bubbles(128, 178, 36, 24, m, h, p, 6)}
        <!-- Glass shading & silver water-drop emblem -->
        <path d="M108,52 L148,52 L146,88 C184,102 204,136 196,176 C188,214 160,228 128,228 C96,228 68,214 60,176 C52,136 72,102 110,88 Z" fill="url(#glassTint)"/>
        <path d="M62,158 Q128,176 194,158" fill="none" stroke="url(#brassGrad)" stroke-width="8"/>
        <path d="M128,148 C138,162 140,174 128,180 C116,174 118,162 128,148 Z" fill="{h}" stroke="{INK}" stroke-width="2.5"/>
        <!-- Specular reflection & cork -->
        <path d="M84,122 C74,148 76,178 92,198" fill="none" stroke="#EAF8FF" stroke-opacity="0.72" stroke-width="6" stroke-linecap="round"/>
        <rect x="112" y="30" width="32" height="24" rx="5" fill="url(#corkGrad)" stroke="{INK}" stroke-width="5"/>
        {brass_ring(128, 56, 24, 7)}
        {brass_ring(128, 86, 21, 6)}
        <!-- Floating water droplet sparks -->
        <circle cx="{174 + twinkle*5:.1f}" cy="{86 - p*18:.1f}" r="4" fill="{h}" filter="url(#glow)"/>
        """
        return wrap_svg(256, 256, body_shell("water", c))

    if item_id == "tide_flask":
        m, h, d = ELEM_COLORS["water"]
        swirl = p * 90.0
        c = f"""
        <!-- Tall pointed spiral tidal ampoule with brass fin guards -->
        <path d="M84,116 L54,144 L76,184 M172,116 L202,144 L180,184" fill="none" stroke="url(#brassGrad)" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round"/>
        <path d="M112,48 L144,48 L142,88 L184,136 C192,174 166,222 128,230 C90,222 64,174 72,136 L114,88 Z" fill="#101A26" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Churning tidal core -->
        <path d="M80,136 L176,136 C182,172 162,216 128,222 C94,216 74,172 80,136 Z" fill="url(#lg_water)"/>
        <g transform="translate(128,168) rotate({swirl:.1f})">
          <path d="M-24,0 C-18,-22 18,-22 24,0 C18,16 -12,16 -16,2" fill="none" stroke="{h}" stroke-width="5" stroke-linecap="round" filter="url(#glow)"/>
        </g>
        {bubbles(128, 174, 30, 26, m, h, p, 5)}
        <path d="M112,48 L144,48 L142,88 L184,136 C192,174 166,222 128,230 C90,222 64,174 72,136 L114,88 Z" fill="url(#glassTint)"/>
        <path d="M90,136 C86,162 94,188 108,204" fill="none" stroke="#FFFFFF" stroke-opacity="0.65" stroke-width="5" stroke-linecap="round"/>
        <polygon points="128,22 142,46 114,46" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        {brass_ring(128, 52, 22, 6)}
        {brass_ring(128, 88, 20, 6)}
        """
        return wrap_svg(256, 256, body_shell("water", c))

    if item_id == "pitch_oil":
        m, h, d = ELEM_COLORS["oil"]
        drip = (p * 18.0) % 18.0
        c = f"""
        <!-- Squat heavy dark ceramic/glass pitch oil jug with iron handle & dripping tar -->
        <path d="M162,102 C202,98 206,154 176,166" fill="none" stroke="url(#ironGrad)" stroke-width="11" stroke-linecap="round"/>
        <path d="M162,102 C202,98 206,154 176,166" fill="none" stroke="{INK}" stroke-width="3" stroke-linecap="round"/>
        <path d="M104,64 L152,64 L150,96 C182,110 194,146 188,186 C182,216 156,228 128,228 C100,228 74,216 68,186 C62,146 74,110 106,96 Z" fill="#1C1410" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Glossy viscous amber-black pitch oil inside -->
        <path d="M76,144 Q104,132 128,144 Q152,156 180,142 C186,178 176,216 128,220 C80,216 70,178 76,144 Z" fill="url(#lg_oil)"/>
        <!-- Thick dripping tar rim at lip -->
        <path d="M102,74 Q128,84 154,74 L150,96 C144,112 138,94 132,108 C126,120 120,96 112,104 L106,92 Z" fill="#2A180D" stroke="{INK}" stroke-width="3.5"/>
        <circle cx="132" cy="{116 + drip:.1f}" r="5.5" fill="{m}" stroke="{INK}" stroke-width="2"/>
        <!-- Riveted iron belly band & flame-hazard warning sigil -->
        <path d="M68,162 Q128,176 188,162 L186,180 Q128,194 70,180 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="3.5"/>
        <polygon points="128,156 140,172 128,188 116,172" fill="{h}" stroke="{INK}" stroke-width="2.5"/>
        <path d="M88,124 C80,148 82,174 96,196" fill="none" stroke="#FFE3B8" stroke-opacity="0.52" stroke-width="5.5" stroke-linecap="round"/>
        <!-- Rope wick stopper -->
        <rect x="112" y="38" width="32" height="28" rx="5" fill="url(#corkGrad)" stroke="{INK}" stroke-width="5"/>
        <path d="M128,38 C128,22 142,18 148,26" fill="none" stroke="{BONE_DARK}" stroke-width="5" stroke-linecap="round"/>
        {brass_ring(128, 66, 28, 7)}
        """
        return wrap_svg(256, 256, body_shell("oil", c))

    if item_id == "tar_venom":
        m, h, d = ELEM_COLORS["oil"]
        vm, vh, _ = ELEM_COLORS["venom"]
        c = f"""
        <!-- Ribbed hexagonal dark tar & toxic venom flask -->
        <polygon points="110,56 146,56 144,92 188,128 182,196 128,228 74,196 68,128 112,92" fill="#181510" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Layered tar bottom + swirling venom veins -->
        <polygon points="75,144 181,144 176,192 128,220 80,192" fill="url(#lg_oil)"/>
        <path d="M82,158 Q112,138 128,162 Q148,184 174,154" fill="none" stroke="{vh}" stroke-width="7" stroke-linecap="round" filter="url(#glow)" opacity="0.88"/>
        <path d="M88,184 Q124,166 164,186" fill="none" stroke="{vm}" stroke-width="5" stroke-linecap="round" opacity="0.82"/>
        {bubbles(128, 176, 30, 22, vm, vh, p, 5)}
        <polygon points="110,56 146,56 144,92 188,128 182,196 128,228 74,196 68,128 112,92" fill="url(#glassTint)"/>
        <!-- Brass corner brackets -->
        <path d="M68,128 L128,144 L188,128" fill="none" stroke="url(#brassGrad)" stroke-width="5"/>
        {wax_seal(128, 146, color="#3A5C1E", r=13)}
        <rect x="112" y="34" width="32" height="24" rx="5" fill="url(#corkGrad)" stroke="{INK}" stroke-width="5"/>
        {brass_ring(128, 58, 23, 6)}
        """
        return wrap_svg(256, 256, body_shell("oil", c))

    if item_id == "napalm_keg":
        m, h, _ = ELEM_COLORS["ember"]
        om, oh, _ = ELEM_COLORS["oil"]
        spark_y = 28 - p * 14
        c = f"""
        <!-- Heavy banded iron-and-brass incendiary Napalm Keg with burning fuse -->
        <path d="M74,82 C104,68 152,68 182,82 C196,120 196,170 182,212 C152,226 104,226 74,212 C60,170 60,120 74,82 Z" fill="#2A1A14" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
        <!-- Glowing molten oil-fire core seen through iron grates -->
        <rect x="86" y="102" width="84" height="88" rx="14" fill="url(#lg_ember)"/>
        <path d="M86,154 Q128,136 170,154 L170,190 L86,190 Z" fill="url(#lg_oil)" opacity="0.82"/>
        <path d="M128,108 C144,132 146,156 128,172 C110,156 112,132 128,108 Z" fill="{h}" filter="url(#glow)"/>
        <!-- Thick riveted iron barrel hoops -->
        <path d="M66,112 Q128,128 190,112 L190,128 Q128,144 66,128 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <path d="M66,170 Q128,186 190,170 L190,186 Q128,202 66,186 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        <!-- Sizzling burning fuse on top -->
        <rect x="114" y="54" width="28" height="22" rx="4" fill="url(#ironGrad)" stroke="{INK}" stroke-width="4.5"/>
        <path d="M128,54 C128,36 150,34 156,22" fill="none" stroke="{BONE_DARK}" stroke-width="6" stroke-linecap="round"/>
        <circle cx="158" cy="{spark_y:.1f}" r="11" fill="{h}" filter="url(#glow)"/>
        <circle cx="158" cy="{spark_y:.1f}" r="5" fill="#FFFFFF"/>
        """
        return wrap_svg(256, 256, body_shell("ember", c))

    if item_id == "plague_bomb":
        m, h, _ = ELEM_COLORS["venom"]
        wm, wh, _ = ELEM_COLORS["water"]
        c = f"""
        <!-- Twin-chambered brass plague grenade blending dark water and toxic miasma -->
        <circle cx="128" cy="148" r="76" fill="#131C18" stroke="{INK}" stroke-width="6"/>
        <!-- Lower water hemisphere + upper swirling toxic gas -->
        <path d="M58,150 Q92,136 128,150 Q164,164 198,150 A72,72 0 0,1 58,150 Z" fill="url(#lg_water)"/>
        <path d="M62,146 A70,70 0 0,1 194,146 Q160,160 128,146 Q96,132 62,146 Z" fill="url(#lg_venom)" opacity="0.9"/>
        {bubbles(128, 146, 44, 34, m, h, p, 7)}
        <!-- Caged brass bio-hazard bands -->
        <circle cx="128" cy="148" r="76" fill="url(#glassTint)"/>
        <path d="M52,148 L204,148 M128,72 L128,224" stroke="url(#brassGrad)" stroke-width="7"/>
        <circle cx="128" cy="148" r="22" fill="#182018" stroke="url(#brassGrad)" stroke-width="5"/>
        <circle cx="128" cy="148" r="9" fill="{h}" filter="url(#glow)"/>
        <!-- Pressure valve cap -->
        <rect x="108" y="42" width="40" height="30" rx="6" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <circle cx="128" cy="34" r="10" fill="url(#ironGrad)" stroke="{INK}" stroke-width="4"/>
        """
        return wrap_svg(256, 256, body_shell("venom", c))

    if item_id == "storm_cell":
        m, h, _ = ELEM_COLORS["volt"]
        fm, fh, _ = ELEM_COLORS["frost"]
        zig = math.sin(p * math.tau * 2) * 8.0
        c = f"""
        <!-- Octagonal brass cryo-voltaic containment battery -->
        <rect x="76" y="64" width="104" height="156" rx="18" fill="#141C24" stroke="{INK}" stroke-width="6"/>
        <rect x="88" y="78" width="80" height="128" rx="10" fill="url(#lg_frost)" opacity="0.82"/>
        <!-- High-voltage core lightning bolt trapped inside frost cylinder -->
        <path d="M128,84 L{114+zig:.1f},134 L138,134 L{118-zig:.1f},196" fill="none" stroke="#FFF9CC" stroke-width="9" stroke-linecap="round" stroke-linejoin="round" filter="url(#glow)"/>
        <path d="M128,84 L{114+zig:.1f},134 L138,134 L{118-zig:.1f},196" fill="none" stroke="{m}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
        <!-- Top & bottom heavy riveted brass caps with copper prongs -->
        <rect x="66" y="54" width="124" height="24" rx="7" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <rect x="66" y="206" width="124" height="24" rx="7" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5"/>
        <path d="M96,54 L96,26 M160,54 L160,26" stroke="url(#brassGrad)" stroke-width="9" stroke-linecap="round"/>
        <path d="M96,30 Q128,{18+zig*0.6:.1f} 160,30" fill="none" stroke="{h}" stroke-width="4.5" filter="url(#glow)"/>
        """
        return wrap_svg(256, 256, body_shell("volt", c))

    # rune_catalyst
    m, h, d = ELEM_COLORS["void"]
    rot = p * 90.0
    c = f"""
    <!-- Outer rotating tarnished brass astrolabe ring -->
    <g transform="translate(128,128) rotate({rot:.1f})">
      <circle r="86" fill="none" stroke="url(#brassGrad)" stroke-width="10"/>
      <circle r="86" fill="none" stroke="{INK}" stroke-width="2.5" stroke-dasharray="12 10"/>
      <circle r="76" fill="none" stroke="{h}" stroke-opacity="0.45" stroke-width="2"/>
      <!-- 4 compass studs -->
      <polygon points="0,-98 8,-82 -8,-82" fill="{BRASS_HI}" stroke="{INK}" stroke-width="2.5"/>
      <polygon points="0,98 8,82 -8,82" fill="{BRASS_HI}" stroke="{INK}" stroke-width="2.5"/>
      <polygon points="-98,0 -82,8 -82,-8" fill="{BRASS_HI}" stroke="{INK}" stroke-width="2.5"/>
      <polygon points="98,0 82,8 82,-8" fill="{BRASS_HI}" stroke="{INK}" stroke-width="2.5"/>
    </g>
    <!-- Inner counter-rotating dark slate alchemical hexagram -->
    <g transform="translate(128,128) rotate({-rot*0.7:.1f})">
      <polygon points="0,-64 56,34 -56,34" fill="#172422" fill-opacity="0.86" stroke="url(#brassGrad)" stroke-width="4.5" stroke-linejoin="round"/>
      <polygon points="0,64 56,-34 -56,-34" fill="none" stroke="{h}" stroke-width="3.5" stroke-linejoin="round" filter="url(#glow)"/>
    </g>
    <!-- Glowing emerald-teal philosopher's gem core -->
    <polygon points="128,88 158,128 128,168 98,128" fill="url(#lg_void)" stroke="{INK}" stroke-width="4" filter="url(#glow)"/>
    <polygon points="128,98 144,128 128,158 112,128" fill="{h}" opacity="{0.65+0.25*twinkle:.2f}"/>
    <circle cx="128" cy="128" r="7" fill="#FFFFFF"/>
    """
    return wrap_svg(256, 256, body_shell("void", c))

# ---------------------------------------------------------------------------
# 13 Dark Gothic Characters (Hero + 12 Enemies/Bosses, 4 frames each)
# Richer organic silhouettes, tattered cloak hems, brass engravings, rim light
# ---------------------------------------------------------------------------
def rim_glow_defs():
    return """
    <radialGradient id="sconceGlow" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#FFB957" stop-opacity="0.50"/>
      <stop offset="30%" stop-color="#E06528" stop-opacity="0.22"/>
      <stop offset="70%" stop-color="#7A2A10" stop-opacity="0.06"/>
      <stop offset="100%" stop-color="#000000" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="floorHaze" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#E07D28" stop-opacity="0.22"/>
      <stop offset="55%" stop-color="#6B2B14" stop-opacity="0.08"/>
      <stop offset="100%" stop-color="#000000" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="archVoid" cx="50%" cy="42%" r="55%">
      <stop offset="0%" stop-color="#1E1818"/>
      <stop offset="62%" stop-color="#100F13"/>
      <stop offset="100%" stop-color="#060508"/>
    </radialGradient>
    <linearGradient id="robeShade" x1="0" y1="0" x2="1" y2="0.3">
      <stop offset="0%" stop-color="#3E3530"/>
      <stop offset="35%" stop-color="#221C1A"/>
      <stop offset="100%" stop-color="#100D0E"/>
    </linearGradient>
    <linearGradient id="armorShade" x1="0" y1="0" x2="1" y2="0.4">
      <stop offset="0%" stop-color="#787886"/>
      <stop offset="35%" stop-color="#40404B"/>
      <stop offset="80%" stop-color="#1F1F26"/>
      <stop offset="100%" stop-color="#121217"/>
    </linearGradient>
    <linearGradient id="crimsonRobe" x1="0" y1="0" x2="1" y2="0.5">
      <stop offset="0%" stop-color="#8A2A2D"/>
      <stop offset="50%" stop-color="#4A141A"/>
      <stop offset="100%" stop-color="#22090D"/>
    </linearGradient>
    <linearGradient id="slateRobe" x1="0" y1="0" x2="1" y2="0.5">
      <stop offset="0%" stop-color="#425B6B"/>
      <stop offset="48%" stop-color="#1E2C36"/>
      <stop offset="100%" stop-color="#0F171D"/>
    </linearGradient>
    <linearGradient id="mossRobe" x1="0" y1="0" x2="1" y2="0.4">
      <stop offset="0%" stop-color="#3D4C38"/>
      <stop offset="45%" stop-color="#20281F"/>
      <stop offset="100%" stop-color="#10150F"/>
    </linearGradient>
    """

def render_char(char_id, f):
    p = f / 4.0
    bob = math.sin(p * math.tau) * 4.5
    sway = math.sin(p * math.tau) * 6.5
    glow_p = 0.72 + 0.28 * math.sin(p * math.tau)
    arm_bob = math.sin(p * math.tau + 0.8) * 5.0

    shadow = f'<ellipse cx="128" cy="236" rx="70" ry="12" fill="{INK}" opacity="0.65"/>'

    def wrap_c(inner):
        return wrap_svg(256, 256, inner, extra_defs=rim_glow_defs())

    if char_id == "alchemist":
        # Flowing Plague-Doctor alchemist facing RIGHT with brass lantern staff
        body = f"""
        {shadow}
        <ellipse cx="182" cy="84" rx="58" ry="58" fill="url(#sconceGlow)" opacity="{glow_p*0.85:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Swirling tattered outer cloak billowing behind -->
          <path d="M104,90 C78,108 {50+sway:.1f},160 {42+sway:.1f},222 L64,212 L74,230 L96,216 L112,232 L134,198 Z" fill="#171316" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <!-- Brass hook-lantern staff held upright -->
          <path d="M172,234 L182,78 C184,58 206,54 206,70" fill="none" stroke="url(#brassGrad)" stroke-width="7.5" stroke-linecap="round"/>
          <g transform="translate(202,{86+arm_bob*0.5:.1f})">
            <path d="M-12,-14 L0,-24 L12,-14 L10,16 L0,24 L-10,16 Z" fill="#1E1815" stroke="{INK}" stroke-width="3.5"/>
            <rect x="-7" y="-8" width="14" height="20" rx="3" fill="#FFBE55" opacity="{glow_p:.2f}"/>
            <path d="M-4,-4 Q0,-10 4,-4 Q2,4 0,8 Q-2,4 -4,-4 Z" fill="#FFF8E2"/>
            <path d="M-12,-4 L12,-4 M-10,6 L10,6" stroke="{INK}" stroke-width="2"/>
          </g>
          <!-- Sculpted leather longcoat with flared split tail -->
          <path d="M102,94 C118,88 144,90 156,100 C166,134 176,184 178,224 L152,216 L142,232 L126,192 L106,232 L90,218 L76,228 C82,180 86,128 102,94 Z" fill="url(#robeShade)" stroke="{INK}" stroke-width="5.2" stroke-linejoin="round"/>
          <!-- Cloak vertical fold & brass stitch trim -->
          <path d="M126,108 C124,142 124,174 126,192 M108,118 C100,152 94,186 92,216 M146,118 C154,154 162,186 168,220" fill="none" stroke="{INK}" stroke-width="2.6" opacity="0.72"/>
          <path d="M90,214 Q112,202 126,188 Q146,204 170,214" fill="none" stroke="{BRASS}" stroke-opacity="0.55" stroke-width="2.5" stroke-dasharray="5 4"/>
          <!-- High ruffled leather collar & brass clasps -->
          <path d="M94,94 Q128,116 160,92 L166,108 Q128,128 88,108 Z" fill="#3B2A22" stroke="{INK}" stroke-width="4"/>
          <!-- Bandolier holding 3 miniature glowing alchemy ampoules -->
          <path d="M98,104 L162,172" stroke="#5A3924" stroke-width="10" stroke-linecap="round"/>
          <circle cx="112" cy="120" r="7.5" fill="#E06528" stroke="{INK}" stroke-width="2.6"/>
          <circle cx="128" cy="136" r="7.5" fill="#7DC2D6" stroke="{INK}" stroke-width="2.6"/>
          <circle cx="144" cy="152" r="7.5" fill="#74B33D" stroke="{INK}" stroke-width="2.6"/>
          <!-- Brass belt & flask pouch -->
          <path d="M88,162 Q128,174 166,162" fill="none" stroke="#422B1E" stroke-width="12"/>
          <rect x="118" y="158" width="16" height="19" rx="3" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
          <!-- Layered shoulder capelet -->
          <path d="M84,104 C92,82 124,78 134,94 C146,78 166,86 172,110 Q148,126 126,118 Q100,126 84,104 Z" fill="#2A201E" stroke="{INK}" stroke-width="4.5"/>
          <path d="M138,94 C150,86 164,92 168,108" fill="none" stroke="{BRASS_HI}" stroke-opacity="0.5" stroke-width="2.5"/>
          <!-- Extended gloved forearm gripping staff -->
          <path d="M150,118 Q170,128 182,{138+arm_bob*0.3:.1f}" fill="none" stroke="#36251E" stroke-width="16" stroke-linecap="round"/>
          <circle cx="182" cy="{138+arm_bob*0.3:.1f}" r="9.5" fill="#593C2C" stroke="{INK}" stroke-width="3.2"/>
          <!-- Sculpted ceramic Plague-Doctor beak mask facing RIGHT -->
          <path d="M104,60 C102,38 142,36 149,58 L189,77 L146,84 C132,96 108,88 104,60 Z" fill="{BONE}" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <path d="M142,68 L188,77 L144,82 C132,82 126,76 142,68 Z" fill="{BONE_DARK}" opacity="0.85"/>
          <path d="M114,56 Q128,74 146,78" fill="none" stroke="{INK}" stroke-width="2" opacity="0.4"/>
          <!-- Brass riveted glowing goggle lens -->
          <circle cx="132" cy="59" r="10.5" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
          <circle cx="132" cy="59" r="6.5" fill="#89E2F5"/>
          <circle cx="130" cy="57" r="2.2" fill="#FFFFFF"/>
          <!-- Dramatic curved wide-brim inquisitor hat -->
          <path d="M52,58 Q96,42 128,44 Q166,42 198,54 Q160,64 128,62 Q86,66 52,58 Z" fill="#1A1619" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <path d="M90,50 L98,18 C116,12 140,12 156,18 L162,49 Z" fill="#252024" stroke="{INK}" stroke-width="4.8"/>
          <path d="M92,42 Q128,48 160,41" fill="none" stroke="url(#brassGrad)" stroke-width="7"/>
          <rect x="132" y="37" width="12" height="12" rx="2" fill="{BRASS_HI}" stroke="{INK}" stroke-width="2.5"/>
        </g>"""
        return wrap_c(body)

    if char_id == "storm_clockmaker":
        # Dark steampunk-gothic Storm Clockmaker facing RIGHT with twin copper Tesla coil staff & brass monocle mask
        arc = math.sin(p * math.tau * 2) * 5.0
        body = f"""
        {shadow}
        <ellipse cx="184" cy="96" rx="64" ry="64" fill="url(#aura_volt)" opacity="{glow_p*0.9:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Billowing dark slate-navy trench cape -->
          <path d="M98,92 C72,110 {48+sway:.1f},162 {42+sway:.1f},222 L66,214 L82,232 L106,216 L128,196 Z" fill="#131B26" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <!-- Back-mounted brass cistern tank & copper dynamo wheel -->
          <rect x="74" y="102" width="28" height="54" rx="10" fill="url(#lg_water)" stroke="url(#brassGrad)" stroke-width="4.5"/>
          <!-- Copper Tesla Arc Staff held right -->
          <line x1="172" y1="232" x2="188" y2="66" stroke="url(#brassGrad)" stroke-width="7.5" stroke-linecap="round"/>
          <circle cx="190" cy="60" r="18" fill="#182028" stroke="url(#brassGrad)" stroke-width="4.5"/>
          <circle cx="190" cy="60" r="9" fill="url(#lg_volt)" filter="url(#glow)"/>
          <path d="M172,44 L190,{30+arc:.1f} L208,44" fill="none" stroke="#FFF8C8" stroke-width="3.5" filter="url(#glow)"/>
          <!-- Tailored gothic clockmaker coat -->
          <path d="M100,92 C118,86 146,88 158,100 C168,136 176,184 176,226 L150,216 L138,232 L124,192 L104,232 L88,218 L76,228 C82,180 86,128 100,92 Z" fill="url(#slateRobe)" stroke="{INK}" stroke-width="5.2" stroke-linejoin="round"/>
          <!-- Brass gear harness & storm ampoules -->
          <path d="M96,106 L160,168" stroke="url(#brassGrad)" stroke-width="9" stroke-linecap="round"/>
          <circle cx="114" cy="124" r="8" fill="#3A8FD6" stroke="{INK}" stroke-width="2.5"/>
          <circle cx="132" cy="142" r="8" fill="#E5B53A" stroke="{INK}" stroke-width="2.5"/>
          <circle cx="148" cy="158" r="7" fill="#7DC2D6" stroke="{INK}" stroke-width="2.5"/>
          <!-- Extended insulated gauntlet -->
          <path d="M150,120 Q168,128 182,{138+arm_bob*0.3:.1f}" fill="none" stroke="#2D3642" stroke-width="16" stroke-linecap="round"/>
          <circle cx="182" cy="{138+arm_bob*0.3:.1f}" r="9.5" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
          <!-- Brass mechanical owl-visored mask facing RIGHT -->
          <path d="M102,58 C102,34 150,34 156,58 L178,74 L148,88 C126,96 104,84 102,58 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <circle cx="136" cy="58" r="12" fill="#182028" stroke="{INK}" stroke-width="3"/>
          <circle cx="136" cy="58" r="7.5" fill="#FFF1A8" filter="url(#glow)"/>
          <!-- Clockwork riveted tricorn / brass top hat -->
          <path d="M62,52 Q128,38 192,50 Q144,62 62,52 Z" fill="#151D26" stroke="url(#brassGrad)" stroke-width="3.5"/>
          <path d="M94,46 L102,16 L154,16 L160,46 Z" fill="#1E2836" stroke="{INK}" stroke-width="4.8"/>
          <circle cx="128" cy="30" r="9" fill="none" stroke="url(#brassGrad)" stroke-width="3.5"/>
        </g>"""
        return wrap_c(body)

    if char_id == "blood_surgeon":
        # Dark gothic Blood Surgeon facing RIGHT with crimson vial-censer scalpel staff & bone skull-plague mask
        body = f"""
        {shadow}
        <ellipse cx="184" cy="96" rx="64" ry="64" fill="url(#aura_blood)" opacity="{glow_p*0.9:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Tattered crimson-lined surgical cloak -->
          <path d="M96,90 C70,110 {44+sway:.1f},160 {38+sway:.1f},222 L62,212 L78,232 L102,216 L124,196 Z" fill="#3B1018" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <!-- Tall bone-and-brass blood siphon glaive held right -->
          <line x1="172" y1="232" x2="188" y2="54" stroke="url(#ironGrad)" stroke-width="7"/>
          <path d="M188,36 C214,54 214,82 188,104 Z" fill="url(#lg_blood)" stroke="{INK}" stroke-width="4"/>
          <circle cx="188" cy="116" r="14" fill="url(#lg_blood)" stroke="url(#brassGrad)" stroke-width="4"/>
          <!-- Heavy dark crimson cathedral surgeon coat -->
          <path d="M100,92 C118,86 146,88 158,100 C168,136 176,184 176,226 L150,216 L138,232 L124,192 L104,232 L88,218 L76,228 C82,180 86,128 100,92 Z" fill="url(#crimsonRobe)" stroke="{INK}" stroke-width="5.2" stroke-linejoin="round"/>
          <!-- Leather surgical apron & glowing blood phials -->
          <path d="M108,112 L152,112 L156,204 L104,204 Z" fill="#1C1417" stroke="{BRASS_DARK}" stroke-width="3"/>
          <circle cx="118" cy="134" r="7.5" fill="#FF6B78" stroke="{INK}" stroke-width="2.5"/>
          <circle cx="136" cy="134" r="7.5" fill="#74B33D" stroke="{INK}" stroke-width="2.5"/>
          <circle cx="128" cy="154" r="7.5" fill="#8AE0C8" stroke="{INK}" stroke-width="2.5"/>
          <!-- Extended crimson-gloved arm -->
          <path d="M150,120 Q168,128 182,{138+arm_bob*0.3:.1f}" fill="none" stroke="#4D1520" stroke-width="16" stroke-linecap="round"/>
          <circle cx="182" cy="{138+arm_bob*0.3:.1f}" r="9.5" fill="#8C2029" stroke="{INK}" stroke-width="3"/>
          <!-- Sculpted bone half-skull mask facing RIGHT + tall gothic hood -->
          <path d="M90,94 C90,46 116,14 140,18 C156,22 164,44 162,76 L146,96 Z" fill="#2A0F15" stroke="{INK}" stroke-width="5"/>
          <path d="M110,56 C112,38 148,38 156,56 L176,74 L146,88 C126,94 110,82 110,56 Z" fill="{BONE}" stroke="{INK}" stroke-width="4.8" stroke-linejoin="round"/>
          <polygon points="130,54 148,58 134,66" fill="#FF4B5C" filter="url(#glow)"/>
          <path d="M138,76 L154,78 M136,82 L150,84" stroke="{INK}" stroke-width="2.5"/>
        </g>"""
        return wrap_c(body)

    if char_id == "ash_acolyte":
        body = f"""
        {shadow}
        <ellipse cx="70" cy="158" rx="52" ry="52" fill="url(#sconceGlow)" opacity="{glow_p*0.85:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Tattered pointed cowl & curved mantle -->
          <path d="M128,16 C144,44 166,68 182,116 C192,152 198,194 202,226 L180,214 L166,232 L144,218 L128,234 L108,218 L86,232 L68,214 C72,174 80,124 94,86 C104,58 116,38 128,16 Z" fill="url(#robeShade)" stroke="{INK}" stroke-width="5.2" stroke-linejoin="round"/>
          <path d="M110,96 C104,140 100,182 96,220 M148,96 C158,142 164,182 172,216" fill="none" stroke="{INK}" stroke-width="2.6" opacity="0.7"/>
          <!-- Charred crimson stole with brass runes -->
          <path d="M112,92 C108,136 104,174 108,214 M144,92 C148,136 152,174 148,214" fill="none" stroke="#8A331C" stroke-width="11" stroke-linecap="round"/>
          <path d="M104,144 L112,144 M144,164 L152,164 M104,182 L112,182" stroke="{BRASS_HI}" stroke-width="3"/>
          <!-- Deep hooded abyss face -->
          <path d="M98,64 C112,42 146,42 158,64 C156,94 142,102 128,104 C114,102 100,94 98,64 Z" fill="#080709" stroke="{INK}" stroke-width="4.2"/>
          <ellipse cx="116" cy="70" rx="6" ry="4" fill="#FF9E3D" filter="url(#glow)"/>
          <ellipse cx="140" cy="70" rx="6" ry="4" fill="#FF9E3D" filter="url(#glow)"/>
          <!-- Ornate swinging brass censer & rising ember smoke -->
          <path d="M94,122 Q78,136 {66+sway:.1f},{150+arm_bob:.1f}" fill="none" stroke="url(#brassGrad)" stroke-width="3.8"/>
          <g transform="translate({66+sway:.1f},{166+arm_bob:.1f})">
            <path d="M-14,-2 L0,-18 L14,-2 L10,16 L0,22 L-10,16 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3.8"/>
            <ellipse cx="0" cy="4" rx="7" ry="6" fill="#FF9233"/>
            <path d="M-6,-18 C-14,-36 4,-44 8,-58" fill="none" stroke="#E06528" stroke-width="5" stroke-linecap="round" opacity="{0.65*glow_p:.2f}"/>
          </g>
          <!-- Bone rosary beads hanging -->
          <circle cx="128" cy="126" r="4" fill="{BONE}" stroke="{INK}" stroke-width="1.5"/>
          <circle cx="128" cy="138" r="4" fill="{BONE}" stroke="{INK}" stroke-width="1.5"/>
          <circle cx="128" cy="150" r="4" fill="{BONE}" stroke="{INK}" stroke-width="1.5"/>
        </g>"""
        return wrap_c(body)

    if char_id == "rust_warden":
        body = f"""
        {shadow}
        <g transform="translate(0,{bob*0.7:.1f})">
          <!-- Ornate tattered cape behind knight -->
          <path d="M108,82 C158,86 196,120 202,226 L168,216 L146,232 L118,212 Z" fill="#2A1D1B" stroke="{INK}" stroke-width="4.5"/>
          <!-- Broad curved plate torso & sculpted legs -->
          <path d="M98,94 C118,76 158,76 178,94 C188,128 182,164 174,190 L102,190 C94,164 88,128 98,94 Z" fill="url(#armorShade)" stroke="{INK}" stroke-width="5.5" stroke-linejoin="round"/>
          <path d="M102,188 L128,188 L126,232 L98,232 Z M144,188 L170,188 L174,232 L146,232 Z" fill="#2E2E36" stroke="{INK}" stroke-width="4.8" stroke-linejoin="round"/>
          <!-- Etched chest cross & rust weathering -->
          <path d="M138,94 L138,184 M102,130 L176,130" stroke="url(#brassGrad)" stroke-width="5" opacity="0.72"/>
          <path d="M114,104 C118,128 112,150 116,174" fill="none" stroke="#9E4720" stroke-width="6" opacity="0.52" stroke-linecap="round"/>
          <!-- Flanged gothic spiked right pauldron & morningstar flail -->
          <path d="M168,88 C196,76 218,100 202,128 L174,122 Z" fill="url(#armorShade)" stroke="{INK}" stroke-width="4.8"/>
          <polygon points="198,84 222,56 188,92" fill="#8D8D9A" stroke="{INK}" stroke-width="3.2"/>
          <g transform="translate(204,{128+arm_bob:.1f}) rotate(20)">
            <path d="M-4,0 L4,0 L6,58 L-6,58 Z" fill="#473022" stroke="{INK}" stroke-width="3"/>
            <circle cx="0" cy="-10" r="17" fill="#3B3A42" stroke="{INK}" stroke-width="4"/>
            <polygon points="0,-34 5,-24 -5,-24" fill="#9A9AA6" stroke="{INK}" stroke-width="2"/>
            <polygon points="24,-10 14,-5 14,-15" fill="#9A9AA6" stroke="{INK}" stroke-width="2"/>
            <polygon points="-24,-10 -14,-5 -14,-15" fill="#9A9AA6" stroke="{INK}" stroke-width="2"/>
          </g>
          <!-- Massive curved rusted kite tower shield facing hero -->
          <path d="M36,78 Q68,62 100,76 L104,168 C100,198 84,220 68,232 C50,220 36,198 34,168 Z" fill="url(#armorShade)" stroke="{INK}" stroke-width="5.5" stroke-linejoin="round"/>
          <path d="M46,88 Q68,78 90,86 L93,164 C90,188 78,206 68,216 C56,206 46,188 44,164 Z" fill="#4F2A1A" opacity="0.58"/>
          <path d="M68,78 L68,220 M40,128 L98,124" stroke="url(#brassGrad)" stroke-width="6.5"/>
          <circle cx="68" cy="126" r="10" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
          <!-- Visored sallet helmet with glowing ember eyes -->
          <path d="M108,88 C104,48 118,28 140,26 C164,28 176,48 172,88 Z" fill="url(#armorShade)" stroke="{INK}" stroke-width="5"/>
          <path d="M112,56 L168,54 L164,66 L114,68 Z" fill="{INK}"/>
          <ellipse cx="128" cy="61" rx="5" ry="3" fill="#FF9838" filter="url(#glow)"/>
          <ellipse cx="148" cy="60" rx="5" ry="3" fill="#FF9838" filter="url(#glow)"/>
          <path d="M138,24 L144,8 L152,26" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
        </g>"""
        return wrap_c(body)

    if char_id == "iron_maiden":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="126" rx="92" ry="96" fill="url(#aura_blood)" opacity="{glow_p*0.85:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Ornate cathedral sunburst iron halo -->
          <g transform="translate(128,68)">
            {"".join(f'<polygon points="0,-78 5,-48 -5,-48" transform="rotate({i*30})" fill="url(#brassGrad)" stroke="{INK}" stroke-width="2"/>' for i in range(12))}
            <circle r="46" fill="none" stroke="url(#brassGrad)" stroke-width="6"/>
            <circle r="38" fill="none" stroke="#B52B3B" stroke-opacity="0.55" stroke-width="2"/>
          </g>
          <!-- Draped crimson shroud & iron sarcophagus silhouette -->
          <path d="M90,82 C70,114 68,146 84,186 L98,234 L158,234 L172,186 C188,146 186,114 166,82 Z" fill="url(#armorShade)" stroke="{INK}" stroke-width="5.8" stroke-linejoin="round"/>
          <!-- Hinged central rift leaking molten crimson light -->
          <path d="M128,84 L128,232" stroke="{INK}" stroke-width="11"/>
          <path d="M128,90 L128,224" stroke="#FF4A5A" stroke-width="4.5" opacity="{glow_p:.2f}" filter="url(#glow)"/>
          <!-- Ornate rib-cage bands across iron body -->
          <path d="M84,124 Q128,136 172,124 M86,158 Q128,170 170,158 M94,192 Q128,202 162,192" fill="none" stroke="url(#brassGrad)" stroke-width="5"/>
          <!-- Curved brutal spikes -->
          <path d="M74,122 L38,108 L78,144 Z M182,122 L218,108 L178,144 Z" fill="#8C8C96" stroke="{INK}" stroke-width="3.6"/>
          <path d="M80,164 L48,172 L86,184 Z M176,164 L208,172 L170,184 Z" fill="#8C8C96" stroke="{INK}" stroke-width="3.6"/>
          <!-- Sculpted bronze weeping saint mask -->
          <path d="M106,38 C116,22 140,22 150,38 C156,66 144,86 128,88 C112,86 100,66 106,38 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4.5"/>
          <ellipse cx="118" cy="54" rx="5" ry="7" fill="{INK}"/>
          <ellipse cx="138" cy="54" rx="5" ry="7" fill="{INK}"/>
          <circle cx="118" cy="56" r="2.6" fill="#FF5566"/>
          <circle cx="138" cy="56" r="2.6" fill="#FF5566"/>
          <path d="M118,62 L116,78 M138,62 L140,78" stroke="#A61F2D" stroke-width="2.5" stroke-linecap="round"/>
        </g>"""
        return wrap_c(body)

    if char_id == "boss_malakor":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="120" rx="112" ry="110" fill="url(#sconceGlow)" opacity="{glow_p:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Ornate pointed cathedral halo behind high priest -->
          <path d="M52,190 C28,118 68,40 128,24 C188,40 228,118 204,190 Z" fill="#2A120A" opacity="0.72" stroke="url(#brassGrad)" stroke-width="8"/>
          <path d="M72,174 C56,120 82,66 128,54 C174,66 200,120 184,174" fill="none" stroke="{BRASS_HI}" stroke-opacity="0.4" stroke-width="3"/>
          <!-- Twin hovering flaming brass braziers -->
          <g transform="translate(46,{104+arm_bob:.1f})">
            <path d="M-22,0 Q0,34 22,0 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4.2"/>
            <path d="M-12,0 C-10,-32 6,-38 14,0 Z" fill="#FF8C2A"/>
            <path d="M-5,0 C-3,-18 4,-20 6,0 Z" fill="#FFF2B2"/>
          </g>
          <g transform="translate(210,{104-arm_bob:.1f})">
            <path d="M-22,0 Q0,34 22,0 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4.2"/>
            <path d="M-14,0 C-6,-38 10,-32 12,0 Z" fill="#FF8C2A"/>
            <path d="M-6,0 C-4,-20 3,-18 5,0 Z" fill="#FFF2B2"/>
          </g>
          <!-- Flowing draped priestly crimson-ash vestments -->
          <path d="M78,94 C98,84 158,84 178,94 C194,138 206,184 206,226 L180,218 L160,234 L128,220 L96,234 L76,218 L50,226 C50,184 62,138 78,94 Z" fill="url(#robeShade)" stroke="{INK}" stroke-width="5.8" stroke-linejoin="round"/>
          <path d="M104,96 C112,140 100,184 96,228 L160,228 C156,184 144,140 152,96 Z" fill="url(#crimsonRobe)" stroke="{BRASS}" stroke-width="3.2"/>
          <path d="M128,108 L128,224" stroke="url(#brassGrad)" stroke-width="5"/>
          <!-- Molten heart reliquary diamond -->
          <polygon points="128,120 150,148 128,176 106,148" fill="#FF9233" stroke="url(#brassGrad)" stroke-width="4.5"/>
          <polygon points="128,132 138,148 128,164 118,148" fill="#FFF6D6"/>
          <!-- Ornate tall horned brass mitre crown -->
          <path d="M96,92 C86,58 92,34 128,8 C164,34 170,58 160,92 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
          <path d="M106,62 C112,48 144,48 150,62 C152,86 104,86 106,62 Z" fill="#120B0A" stroke="{INK}" stroke-width="3.8"/>
          <ellipse cx="118" cy="68" rx="6" ry="3.8" fill="#FFCE6B"/>
          <ellipse cx="138" cy="68" rx="6" ry="3.8" fill="#FFCE6B"/>
        </g>"""
        return wrap_c(body)

    if char_id == "leech_harvester":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="130" rx="80" ry="82" fill="url(#aura_venom)" opacity="{glow_p*0.8:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Back curved glass venom canister with bubbling fluid -->
          <path d="M138,72 C172,72 184,92 184,128 C184,162 172,178 138,178 Z" fill="#121E10" stroke="url(#brassGrad)" stroke-width="5"/>
          <rect x="142" y="102" width="36" height="64" rx="14" fill="url(#lg_venom)"/>
          {bubbles(160, 134, 12, 20, *ELEM_COLORS["venom"][:2], p, 3)}
          <!-- Hunched curved waxed-oilskin plague coat -->
          <path d="M92,88 C118,74 146,82 158,108 L176,226 L142,218 L124,232 L98,218 L74,228 C78,180 80,126 92,88 Z" fill="url(#mossRobe)" stroke="{INK}" stroke-width="5.2" stroke-linejoin="round"/>
          <!-- Long curved glass-tipped harvest scythe -->
          <path d="M92,134 L48,84 C60,52 94,48 112,72" fill="none" stroke="url(#ironGrad)" stroke-width="9" stroke-linecap="round"/>
          <circle cx="50" cy="88" r="7" fill="#C3F073"/>
          <!-- Brass respirator head with dual glowing venom goggles -->
          <ellipse cx="114" cy="68" rx="30" ry="28" fill="#2A3028" stroke="{INK}" stroke-width="5"/>
          <path d="M106,84 Q92,98 86,112 L106,116 Q116,102 120,88 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3.2"/>
          <circle cx="99" cy="68" r="10.5" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
          <circle cx="122" cy="66" r="10.5" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
          <circle cx="99" cy="68" r="6" fill="#A6F060"/>
          <circle cx="122" cy="66" r="6" fill="#A6F060"/>
        </g>"""
        return wrap_c(body)

    if char_id == "slag_golem":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="136" rx="92" ry="82" fill="url(#aura_venom)" opacity="{glow_p*0.7:.2f}"/>
        <g transform="translate(0,{bob*0.6:.1f})">
          <!-- Craggy organic stone-slag silhouette -->
          <path d="M60,118 L76,78 L114,56 L152,60 L186,84 L204,126 L186,184 L174,226 L142,226 L132,196 L120,196 L112,226 L78,226 L68,184 Z" fill="#2E2D29" stroke="{INK}" stroke-width="5.8" stroke-linejoin="round"/>
          <path d="M132,58 L186,84 L204,126 L184,186 L132,188 Z" fill="#1C1B19" opacity="0.55"/>
          <!-- Glowing jagged toxic magma fissures -->
          <path d="M90,104 L118,128 L108,154 M160,100 L134,132 L156,162 M118,128 L134,132" fill="none" stroke="#9CE04E" stroke-width="5.5" stroke-linecap="round" filter="url(#glow)"/>
          <!-- Craggy heavy fists -->
          <path d="M34,134 L68,120 L78,176 L58,200 L30,180 Z" fill="#3B3732" stroke="{INK}" stroke-width="5"/>
          <path d="M222,134 L188,120 L178,176 L198,200 L226,180 Z" fill="#3B3732" stroke="{INK}" stroke-width="5"/>
          <!-- Riveted iron furnace crest head -->
          <path d="M100,74 L106,36 L128,28 L150,36 L156,74 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="5"/>
          <path d="M108,52 L148,52 L144,64 L112,64 Z" fill="#0B0F0B"/>
          <circle cx="118" cy="58" r="4.5" fill="#C3F073"/>
          <circle cx="138" cy="58" r="4.5" fill="#C3F073"/>
        </g>"""
        return wrap_c(body)

    if char_id == "shadow_ravens":
        def raven(cx, cy, sc, phase):
            w = math.sin((p + phase) * math.tau) * 20
            return f"""
            <g transform="translate({cx},{cy}) scale({sc})">
              <path d="M-10,2 Q-42,{-38+w:.1f} -78,{-8+w:.1f} L-60,4 L-70,16 L-44,12 L-16,18 Z" fill="#18171C" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
              <path d="M10,2 Q42,{-38-w:.1f} 78,{-8-w:.1f} L60,4 L70,16 L44,12 L16,18 Z" fill="#18171C" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
              <path d="M-18,-6 C-16,-24 16,-24 18,-6 C22,12 12,28 0,32 C-12,28 -22,12 -18,-6 Z" fill="#25242D" stroke="{INK}" stroke-width="4"/>
              <polygon points="-12,-10 -38,0 -12,6" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
              <circle cx="-6" cy="-8" r="4.2" fill="#8AE0C8"/>
              <path d="M-8,28 L-20,52 L0,38 L16,52 L8,28 Z" fill="#131216" stroke="{INK}" stroke-width="3"/>
            </g>"""
        body = f"""
        {shadow}
        <ellipse cx="128" cy="126" rx="92" ry="86" fill="url(#aura_void)" opacity="{glow_p*0.85:.2f}"/>
        {raven(76, 86 + bob*0.8, 0.72, 0.2)}
        {raven(180, 108 - bob*0.8, 0.76, 0.55)}
        {raven(128, 138 + bob, 1.08, 0.0)}
        """
        return wrap_c(body)

    if char_id == "boss_vespera":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="124" rx="112" ry="104" fill="url(#aura_venom)" opacity="{glow_p:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Swirling toxic mist & brass-ringed floating alembic orbs -->
          <circle cx="48" cy="{114+arm_bob:.1f}" r="22" fill="url(#lg_venom)" stroke="url(#brassGrad)" stroke-width="5"/>
          <circle cx="40" cy="{106+arm_bob:.1f}" r="5" fill="#FFFFFF" opacity="0.7"/>
          <circle cx="208" cy="{114-arm_bob:.1f}" r="22" fill="url(#lg_blood)" stroke="url(#brassGrad)" stroke-width="5"/>
          <circle cx="200" cy="{106-arm_bob:.1f}" r="5" fill="#FFFFFF" opacity="0.7"/>
          <!-- High sweeping cathedral wing collar -->
          <path d="M98,92 C72,62 56,40 44,36 C68,62 66,94 82,114 Z" fill="#2A3628" stroke="url(#brassGrad)" stroke-width="4"/>
          <path d="M158,92 C184,62 200,40 212,36 C188,62 190,94 174,114 Z" fill="#2A3628" stroke="url(#brassGrad)" stroke-width="4"/>
          <!-- Sweeping ragged matriarch mantle -->
          <path d="M88,82 C108,74 148,74 168,82 C188,136 204,186 204,228 L176,216 L154,234 L128,218 L102,234 L80,216 L52,228 C52,186 68,136 88,82 Z" fill="url(#mossRobe)" stroke="{INK}" stroke-width="5.8" stroke-linejoin="round"/>
          <!-- Glass-ribbed alembic torso revealing glowing venom -->
          <path d="M104,104 C118,98 138,98 152,104 L144,188 C138,208 118,208 112,188 Z" fill="#0F1812" stroke="url(#brassGrad)" stroke-width="4.5"/>
          <path d="M111,142 Q128,134 145,142 L141,182 C137,200 119,200 115,182 Z" fill="url(#lg_venom)"/>
          {bubbles(128, 166, 12, 16, *ELEM_COLORS["venom"][:2], p, 3)}
          <!-- Porcelain weeping beak mask & delicate brass antler crown -->
          <path d="M106,56 C112,26 144,26 150,56 C146,74 134,88 128,96 C122,88 110,74 106,56 Z" fill="{BONE}" stroke="{INK}" stroke-width="4.8"/>
          <ellipse cx="117" cy="56" rx="5" ry="6" fill="{INK}"/><circle cx="117" cy="57" r="2.8" fill="#C3F073"/>
          <ellipse cx="139" cy="56" rx="5" ry="6" fill="{INK}"/><circle cx="139" cy="57" r="2.8" fill="#C3F073"/>
          <path d="M104,40 C92,24 80,18 76,6 M128,32 L128,4 M152,40 C164,24 176,18 180,6" fill="none" stroke="url(#brassGrad)" stroke-width="4.5" stroke-linecap="round"/>
        </g>"""
        return wrap_c(body)

    if char_id == "frost_inquisitor":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="126" rx="82" ry="86" fill="url(#aura_frost)" opacity="{glow_p*0.85:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Sweeping frost mantle with jagged icicle hem -->
          <path d="M88,88 C110,76 146,76 168,88 C184,132 192,184 190,228 L164,216 L142,232 L128,212 L110,232 L86,216 L66,228 C64,184 72,132 88,88 Z" fill="url(#slateRobe)" stroke="{INK}" stroke-width="5.5" stroke-linejoin="round"/>
          <path d="M114,96 L128,212 L142,96 Z" fill="#D8F6FF" opacity="0.16"/>
          <!-- Tall etched frost halberd -->
          <line x1="66" y1="28" x2="72" y2="232" stroke="url(#ironGrad)" stroke-width="7"/>
          <path d="M66,34 C44,54 32,74 36,96 C48,88 58,92 66,110 Z" fill="url(#lg_frost)" stroke="{INK}" stroke-width="4"/>
          <path d="M44,68 L62,56" stroke="#FFFFFF" stroke-width="2.5" opacity="0.8"/>
          <!-- Tall pointed cathedral inquisitor hood -->
          <path d="M96,90 C104,54 116,28 128,8 C140,28 152,54 160,90 Q128,108 96,90 Z" fill="#1C2C38" stroke="{INK}" stroke-width="5"/>
          <path d="M108,68 C118,58 138,58 148,68 C144,86 112,86 108,68 Z" fill="#0B1116"/>
          <ellipse cx="118" cy="70" rx="5" ry="3.2" fill="#D8F6FF"/>
          <ellipse cx="138" cy="70" rx="5" ry="3.2" fill="#D8F6FF"/>
          <polygon points="184,120 212,104 198,144" fill="url(#lg_frost)" stroke="{INK}" stroke-width="3"/>
        </g>"""
        return wrap_c(body)

    if char_id == "volt_automaton":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="128" rx="88" ry="86" fill="url(#aura_volt)" opacity="{glow_p*0.8:.2f}"/>
        <g transform="translate(0,{bob*0.8:.1f})">
          <!-- Rounded riveted brass diving-bell boiler chassis -->
          <path d="M74,108 C74,78 182,78 182,108 L186,166 C186,192 70,192 70,166 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="5.8" stroke-linejoin="round"/>
          <circle cx="128" cy="138" r="26" fill="#17161B" stroke="{INK}" stroke-width="4.5"/>
          <circle cx="128" cy="138" r="16" fill="url(#lg_volt)"/>
          <circle cx="122" cy="132" r="5" fill="#FFFFFF" opacity="0.8"/>
          <!-- Twin Tesla shoulder pylons with copper rings & live arc -->
          <path d="M48,120 L54,58 L72,58 L76,120 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="4"/>
          <path d="M180,120 L184,58 L202,58 L208,120 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="4"/>
          <path d="M62,56 L94,28 L128,42 L162,24 L194,56" fill="none" stroke="#FFF1A8" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" filter="url(#glow)"/>
          <!-- Heavy articulated brass piston legs -->
          <path d="M88,186 L120,186 L116,232 L84,232 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="4.8"/>
          <path d="M136,186 L168,186 L172,232 L140,232 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="4.8"/>
          <!-- Clockwork monocle dome helmet -->
          <path d="M96,86 C96,38 160,38 160,86 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="5"/>
          <circle cx="128" cy="66" r="15" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3.5"/>
          <circle cx="128" cy="66" r="8.5" fill="#FFF1A8"/>
        </g>"""
        return wrap_c(body)

    if char_id == "dark_alchemist":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="128" rx="92" ry="88" fill="url(#aura_void)" opacity="{glow_p*0.8:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <path d="M78,86 C108,74 148,74 178,86 C194,134 202,186 202,228 L174,216 L152,234 L128,218 L104,234 L82,216 L54,228 C54,186 62,134 78,86 Z" fill="url(#robeShade)" stroke="{INK}" stroke-width="5.5" stroke-linejoin="round"/>
          <!-- Floating twin forbidden flasks -->
          <circle cx="58" cy="{134+arm_bob:.1f}" r="19" fill="url(#lg_blood)" stroke="url(#brassGrad)" stroke-width="4.2"/>
          <circle cx="198" cy="{134-arm_bob:.1f}" r="19" fill="url(#lg_void)" stroke="url(#brassGrad)" stroke-width="4.2"/>
          <!-- Beaked brass-iron mirror mask facing hero (left) -->
          <path d="M154,58 C152,36 112,38 106,60 L66,80 L114,88 C134,96 152,86 154,58 Z" fill="#2A3030" stroke="url(#brassGrad)" stroke-width="4.5" stroke-linejoin="round"/>
          <circle cx="124" cy="62" r="7.5" fill="#FF5E6C"/>
          <!-- Curved dark brimmed eclipse hat -->
          <path d="M54,56 Q128,40 202,56 Q128,70 54,56 Z" fill="#101212" stroke="{BRASS}" stroke-width="3.5"/>
          <path d="M94,48 L128,8 L162,48 Z" fill="#191D1D" stroke="{INK}" stroke-width="5"/>
        </g>"""
        return wrap_c(body)

    if char_id == "mercury_leech":
        coil = math.sin(p * math.tau) * 8.0
        body = f"""
        {shadow}
        <ellipse cx="128" cy="144" rx="92" ry="76" fill="url(#aura_water)" opacity="{glow_p*0.9:.2f}"/>
        <!-- Cracked brass cistern drain base -->
        <ellipse cx="128" cy="222" rx="74" ry="18" fill="#1A2634" stroke="url(#brassGrad)" stroke-width="5"/>
        <ellipse cx="128" cy="222" rx="54" ry="11" fill="url(#lg_water)"/>
        <g transform="translate(0,{bob*0.7:.1f})">
          <!-- Undulating metallic quicksilver serpent-leech body -->
          <path d="M84,220 C68,186 {168+coil:.1f},176 {154-coil:.1f},136 C{142-coil:.1f},102 78,108 88,68 C94,42 138,34 156,56 C168,72 152,96 134,94 C112,92 126,120 148,130 C186,148 188,196 164,222 Z" fill="url(#lg_water)" stroke="{INK}" stroke-width="5.5" stroke-linejoin="round"/>
          <!-- Liquid silver specular spine highlights -->
          <path d="M96,64 C112,48 136,48 146,62 M138,136 C164,154 168,188 152,212" fill="none" stroke="#EAF8FF" stroke-opacity="0.78" stroke-width="6" stroke-linecap="round"/>
          <!-- Riveted iron collar & glowing jaws facing left -->
          <path d="M84,68 L52,58 L64,74 L50,86 L86,84 Z" fill="#0B131D" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
          <polygon points="62,64 74,69 64,72" fill="{BONE}"/>
          <polygon points="60,82 74,78 64,75" fill="{BONE}"/>
          <circle cx="106" cy="58" r="7" fill="#0B1219" stroke="url(#brassGrad)" stroke-width="2.5"/>
          <circle cx="106" cy="58" r="3.6" fill="#AEE0FF" filter="url(#glow)"/>
          <!-- Floating mercury droplets -->
          <circle cx="{60 + sway:.1f}" cy="{134 - bob:.1f}" r="8" fill="url(#lg_water)" stroke="{INK}" stroke-width="3"/>
          <circle cx="{196 - sway:.1f}" cy="{104 + bob:.1f}" r="6.5" fill="#AEE0FF" stroke="{INK}" stroke-width="2.5"/>
        </g>"""
        return wrap_c(body)

    if char_id == "mire_shaman":
        body = f"""
        {shadow}
        <ellipse cx="128" cy="128" rx="92" ry="88" fill="url(#aura_venom)" opacity="{glow_p*0.85:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Smoking bog-totem staff held left -->
          <line x1="60" y1="36" x2="66" y2="232" stroke="#4D3520" stroke-width="9" stroke-linecap="round"/>
          <circle cx="60" cy="48" r="22" fill="#212B1E" stroke="url(#brassGrad)" stroke-width="4"/>
          <circle cx="60" cy="48" r="11" fill="url(#lg_venom)" filter="url(#glow)"/>
          <path d="M40,26 Q60,8 80,26" fill="none" stroke="{BONE_DARK}" stroke-width="5" stroke-linecap="round"/>
          <!-- Hunched moss-and-tar tattered swamp robes -->
          <path d="M86,88 C114,74 154,78 176,94 C194,136 202,188 198,228 L172,216 L150,234 L126,218 L100,232 L78,216 L58,228 C60,182 70,132 86,88 Z" fill="url(#mossRobe)" stroke="{INK}" stroke-width="5.5" stroke-linejoin="round"/>
          <!-- Dripping dark tar shawl & bone talismans -->
          <path d="M82,92 Q128,118 178,94 L184,132 L162,120 L146,144 L128,124 L110,144 L94,120 L76,132 Z" fill="url(#lg_oil)" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
          <circle cx="114" cy="148" r="7" fill="{BONE}" stroke="{INK}" stroke-width="2.5"/>
          <circle cx="132" cy="154" r="8" fill="{BONE}" stroke="{INK}" stroke-width="2.5"/>
          <circle cx="150" cy="148" r="7" fill="{BONE}" stroke="{INK}" stroke-width="2.5"/>
          <!-- Carved wooden bog-witch mask with mossy antlers -->
          <path d="M98,42 C108,24 150,24 160,42 C164,68 150,94 128,98 C106,94 94,68 98,42 Z" fill="#3B2B20" stroke="{INK}" stroke-width="5"/>
          <path d="M104,34 C88,18 82,8 88,4 M154,34 C170,18 176,8 170,4" fill="none" stroke="{BONE_DARK}" stroke-width="5.5" stroke-linecap="round"/>
          <polygon points="108,58 122,64 110,70" fill="#C3F073" filter="url(#glow)"/>
          <polygon points="148,58 134,64 146,70" fill="#C3F073" filter="url(#glow)"/>
          <!-- Bubbling venom censer in right hand -->
          <circle cx="192" cy="{152+arm_bob:.1f}" r="18" fill="url(#lg_venom)" stroke="url(#brassGrad)" stroke-width="4"/>
          {bubbles(192, 152 + arm_bob, 10, 12, *ELEM_COLORS["venom"][:2], p, 3)}
        </g>"""
        return wrap_c(body)

    if char_id == "mirror_fiend":
        shard_y = math.sin(p * math.tau) * 7.0
        body = f"""
        {shadow}
        <ellipse cx="128" cy="126" rx="94" ry="96" fill="url(#aura_void)" opacity="{glow_p*0.85:.2f}"/>
        <g transform="translate(0,{bob:.1f})">
          <!-- Floating jagged silver mirror shards orbiting -->
          <polygon points="36,{94+shard_y:.1f} 60,{78+shard_y:.1f} 52,{126+shard_y:.1f}" fill="#C8DCE6" stroke="url(#brassGrad)" stroke-width="3.5"/>
          <polygon points="220,{104-shard_y:.1f} 194,{86-shard_y:.1f} 204,{138-shard_y:.1f}" fill="#C8DCE6" stroke="url(#brassGrad)" stroke-width="3.5"/>
          <polygon points="44,{178-shard_y*0.8:.1f} 68,{162-shard_y*0.8:.1f} 64,{198-shard_y*0.8:.1f}" fill="#8AE0C8" stroke="{INK}" stroke-width="3"/>
          <!-- Tall ornate cracked gothic hand-mirror silhouette -->
          <path d="M80,78 C80,26 176,26 176,78 L184,184 L128,228 L72,184 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
          <!-- Reflective dark silver-glass interior with crimson cracks -->
          <path d="M90,82 C90,42 166,42 166,82 L172,176 L128,214 L84,176 Z" fill="#18222A" stroke="{INK}" stroke-width="4"/>
          <path d="M94,76 L158,58 L114,142 L166,130 L102,192" fill="none" stroke="#E2F2FA" stroke-opacity="0.65" stroke-width="3.2"/>
          <path d="M128,50 L118,118 L142,148 L124,208" fill="none" stroke="#FF6B78" stroke-width="3.2" filter="url(#glow)"/>
          <!-- Phantom spectral claws & glowing slit eyes inside glass -->
          <path d="M72,138 L44,126 L56,154 L76,158 Z" fill="#2A3B42" stroke="{INK}" stroke-width="4"/>
          <path d="M184,138 L212,126 L200,154 L180,158 Z" fill="#2A3B42" stroke="{INK}" stroke-width="4"/>
          <polygon points="104,92 122,98 106,104" fill="#FF6B78" filter="url(#glow)"/>
          <polygon points="152,92 134,98 150,104" fill="#FF6B78" filter="url(#glow)"/>
          <!-- Gothic spire crown atop frame -->
          <polygon points="128,8 142,36 114,36" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4"/>
        </g>"""
        return wrap_c(body)

    # boss_eclipse — Act 3 Final Boss
    rot = p * 90.0
    body = f"""
    {shadow}
    <ellipse cx="128" cy="122" rx="116" ry="116" fill="url(#sconceGlow)" opacity="{glow_p*0.95:.2f}"/>
    <g transform="translate(128,116)">
      <g transform="rotate({rot:.1f})">
        <circle r="86" fill="none" stroke="url(#brassGrad)" stroke-width="9"/>
        <circle r="86" fill="none" stroke="#FF6B78" stroke-width="2.5" stroke-dasharray="14 10"/>
        <polygon points="0,-106 10,-84 -10,-84" fill="#FFAF4D" stroke="{INK}" stroke-width="3"/>
        <polygon points="0,106 10,84 -10,84" fill="#FFAF4D" stroke="{INK}" stroke-width="3"/>
        <polygon points="-106,0 -84,10 -84,-10" fill="#FFAF4D" stroke="{INK}" stroke-width="3"/>
        <polygon points="106,0 84,10 84,-10" fill="#FFAF4D" stroke="{INK}" stroke-width="3"/>
      </g>
      <circle r="56" fill="#0A090B" stroke="#FF8C2A" stroke-width="4.5"/>
    </g>
    <g transform="translate(0,{bob:.1f})">
      <!-- Sweeping tattered sovereign robes -->
      <path d="M74,98 C100,82 156,82 182,98 C202,142 214,190 212,230 L184,218 L160,236 L128,220 L96,236 L72,218 L44,230 C42,190 54,142 74,98 Z" fill="#161419" stroke="{INK}" stroke-width="5.8" stroke-linejoin="round"/>
      <path d="M98,108 L158,108 L170,228 L86,228 Z" fill="url(#crimsonRobe)" stroke="url(#brassGrad)" stroke-width="3.8"/>
      <!-- Glowing Philosopher's Core Alembic on chest -->
      <circle cx="128" cy="156" r="24" fill="url(#lg_ember)" stroke="url(#brassGrad)" stroke-width="5"/>
      <circle cx="128" cy="156" r="10" fill="#FFF7DF"/>
      <!-- Floating clawed brass gauntlets -->
      <path d="M56,{134+arm_bob:.1f} L28,114 L42,160 L66,168 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4.5" stroke-linejoin="round"/>
      <path d="M200,{134-arm_bob:.1f} L228,114 L214,160 L190,168 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4.5" stroke-linejoin="round"/>
      <!-- Faceless eclipse mask & jagged crown -->
      <path d="M96,86 C96,42 160,42 160,86 C154,108 102,108 96,86 Z" fill="#0B0A0D" stroke="url(#brassGrad)" stroke-width="4.8"/>
      <ellipse cx="115" cy="70" rx="8.5" ry="4.5" fill="#FFCE6B"/>
      <ellipse cx="141" cy="70" rx="8.5" ry="4.5" fill="#FFCE6B"/>
      <path d="M98,46 L84,18 L112,38 L128,6 L144,38 L172,18 L158,46 Z" fill="url(#brassGrad)" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
    </g>"""
    return wrap_c(body)

# ---------------------------------------------------------------------------
# Atmospheric Dungeon Background, Menu Cover & App Icon
# ---------------------------------------------------------------------------
def render_dungeon_bg():
    w, h = 900, 520
    bricks = []
    for row in range(12):
        y = row * 46
        ox = 45 if row % 2 else 0
        for col in range(11):
            x = col * 90 - ox
            shade = 24 + ((row * 7 + col * 13) % 14)
            bricks.append(f'<rect x="{x}" y="{y}" width="88" height="44" rx="2" fill="rgb({shade},{shade-1},{shade+3})" stroke="{INK}" stroke-width="2.5" opacity="0.78"/>')
    sconces = ""
    for sx in (155, 745):
        sconces += f"""
        <circle cx="{sx}" cy="176" r="195" fill="url(#sconceGlow)"/>
        <rect x="{sx-6}" y="190" width="12" height="46" rx="2" fill="url(#brassGrad)" stroke="{INK}" stroke-width="3"/>
        <path d="M{sx-16},190 L{sx+16},190 L{sx+10},208 L{sx-10},208 Z" fill="url(#ironGrad)" stroke="{INK}" stroke-width="3"/>
        <path d="M{sx},142 C{sx+16},168 {sx+13},188 {sx},190 C{sx-13},188 {sx-16},168 {sx},142 Z" fill="#FF9838"/>
        <path d="M{sx},158 C{sx+8},174 {sx+6},186 {sx},188 C{sx-6},186 {sx-8},174 {sx},158 Z" fill="#FFF7DF"/>"""

    inner = f"""
    <rect width="{w}" height="{h}" fill="#141318"/>
    <g>{"".join(bricks)}</g>
    <!-- Giant central gothic pointed arch -->
    <path d="M225,430 L225,212 C225,88 360,34 450,20 C540,34 675,88 675,212 L675,430 Z" fill="url(#archVoid)" stroke="{INK}" stroke-width="10"/>
    <path d="M248,430 L248,218 C248,108 368,58 450,46 C532,58 652,108 652,218 L652,430 Z" fill="none" stroke="url(#brassGrad)" stroke-opacity="0.34" stroke-width="4.5"/>
    <!-- Subtle warm radial haze behind fighters & floor flagstones -->
    <ellipse cx="450" cy="410" rx="380" ry="120" fill="url(#floorHaze)"/>
    <rect x="0" y="405" width="{w}" height="115" fill="#1C191E" stroke="{INK}" stroke-width="4"/>
    <path d="M0,445 L{w},445 M0,485 L{w},485 M140,405 L90,520 M310,405 L285,520 M450,405 L450,520 M590,405 L615,520 M760,405 L810,520" stroke="{INK}" stroke-width="3" opacity="0.82"/>
    <ellipse cx="450" cy="446" rx="230" ry="26" fill="none" stroke="{BRASS}" stroke-opacity="0.34" stroke-width="3" stroke-dasharray="16 8"/>
    <!-- Hanging chains -->
    <path d="M300,0 L300,136 M600,0 L600,150" stroke="{BRASS_DARK}" stroke-width="5.5" stroke-dasharray="11 5"/>
    {sconces}
    <radialGradient id="vig" cx="50%" cy="48%" r="68%">
      <stop offset="38%" stop-color="#000" stop-opacity="0"/>
      <stop offset="100%" stop-color="#060508" stop-opacity="0.78"/>
    </radialGradient>
    <rect width="{w}" height="{h}" fill="url(#vig)"/>
    """
    return wrap_svg(w, h, inner, extra_defs=rim_glow_defs())

def compose_menu_cover(bg_img, hero_frame, boss_frame, flasks):
    w, h = 960, 600
    bg = bg_img.resize((w, h), Image.Resampling.LANCZOS).convert("RGBA")
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    # Soft crimson-amber eclipse aura behind boss silhouette
    cx, cy = 635, 255
    for r in range(240, 20, -8):
        a = int(12 * (1 - r / 240))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(224, 101, 40, a))
    bg = Image.alpha_composite(bg, overlay)

    boss_rs = boss_frame.resize((360, 360), Image.Resampling.LANCZOS)
    hero_rs = hero_frame.resize((370, 370), Image.Resampling.LANCZOS)
    bg.alpha_composite(boss_rs, (455, 88))
    bg.alpha_composite(hero_rs, (98, 178))

    positions = [(46, 392, 124), (420, 412, 134), (620, 404, 130), (792, 382, 128)]
    for img, (fx, fy, sz) in zip(flasks, positions):
        bg.alpha_composite(img.resize((sz, sz), Image.Resampling.LANCZOS), (fx, fy))

    bd = ImageDraw.Draw(bg)
    bd.rectangle([6, 6, w - 7, h - 7], outline=(196, 155, 84, 165), width=4)
    return bg

def render_bg_pil(w, h):
    # Used quickly for cover base
    img = Image.new("RGBA", (w, h), (16, 15, 20, 255))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / h
        r = int(28 * (1 - t) + 14 * t)
        g = int(24 * (1 - t) + 12 * t)
        b = int(30 * (1 - t) + 16 * t)
        d.line([(0, y), (w, y)], fill=(r, g, b, 255))
    # Stone brick silhouette
    for row in range(13):
        yy = row * 48
        ox = 48 if row % 2 else 0
        for col in range(12):
            xx = col * 96 - ox
            d.rectangle([xx, yy, xx + 93, yy + 45], outline=(9, 8, 12, 220), width=2)
    # Stone floor ledge
    d.rectangle([0, 468, w, h], fill=(28, 24, 24, 255))
    d.line([(0, 468), (w, 468)], fill=(196, 155, 84, 120), width=3)
    return img

def compose_app_icon(hero_frame, ember_frame):
    sz = 512
    img = Image.new("RGBA", (sz, sz), (16, 14, 18, 255))
    d = ImageDraw.Draw(img)
    cx, cy = sz // 2, sz // 2
    for r in range(300, 0, -4):
        t = r / 300.0
        cr = int(218 * (1 - t) + 18 * t)
        cg = int(112 * (1 - t) + 14 * t)
        cb = int(42 * (1 - t) + 18 * t)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(cr, cg, cb, 255))
    d.rounded_rectangle([20, 20, sz - 20, sz - 20], radius=94, outline=(196, 155, 84, 255), width=16)
    d.rounded_rectangle([38, 38, sz - 38, sz - 38], radius=78, outline=(13, 12, 15, 240), width=6)
    img.alpha_composite(hero_frame.resize((350, 350), Image.Resampling.LANCZOS), (42, 92))
    img.alpha_composite(ember_frame.resize((210, 210), Image.Resampling.LANCZOS), (272, 216))
    return img

def install_platform_icons(icon):
    android_res = PROJECT_DIR / "android" / "app" / "src" / "main" / "res"
    for folder, px in [("mipmap-mdpi", 48), ("mipmap-hdpi", 72), ("mipmap-xhdpi", 96), ("mipmap-xxhdpi", 144), ("mipmap-xxxhdpi", 192)]:
        d = android_res / folder
        if d.is_dir():
            icon.resize((px, px), Image.Resampling.LANCZOS).save(d / "ic_launcher.png", "PNG")
    web_dir = PROJECT_DIR / "web"
    if web_dir.is_dir():
        icon.resize((64, 64), Image.Resampling.LANCZOS).save(web_dir / "favicon.png", "PNG")
        icons_dir = web_dir / "icons"
        icons_dir.mkdir(exist_ok=True)
        for name, px in [("Icon-192.png", 192), ("Icon-512.png", 512), ("Icon-maskable-192.png", 192), ("Icon-maskable-512.png", 512)]:
            icon.resize((px, px), Image.Resampling.LANCZOS).save(icons_dir / name, "PNG")

def make_contact_sheet(entries, out_path, cols=4):
    cell = 190
    rows = math.ceil(len(entries) / cols)
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (25, 24, 30, 255))
    d = ImageDraw.Draw(sheet)
    for i, (label, img) in enumerate(entries):
        r, c = divmod(i, cols)
        x0, y0 = c * cell, r * cell
        d.rectangle([x0 + 4, y0 + 4, x0 + cell - 5, y0 + cell - 5], fill=(34, 30, 32, 255), outline=(196, 155, 84, 150), width=2)
        sp = img.resize((cell - 24, cell - 40), Image.Resampling.LANCZOS)
        sheet.alpha_composite(sp, (x0 + 12, y0 + 8))
        d.rectangle([x0 + 4, y0 + cell - 26, x0 + cell - 5, y0 + cell - 5], fill=(13, 12, 15, 230))
        d.text((x0 + 10, y0 + cell - 21), label, fill=(230, 217, 194, 255))
    sheet.save(out_path, "PNG")

ITEMS = [
    "ember_flask", "sulfur_jar",
    "cistern_water", "tide_flask",
    "frost_vial", "glacier_chalice",
    "venom_extract", "dark_mushroom",
    "volt_coil", "storm_jar",
    "pitch_oil", "tar_venom",
    "blood_nectar", "leech_jar",
    "void_ash", "rune_catalyst",
    "napalm_keg", "plague_bomb", "storm_cell",
]

CHARS = [
    "alchemist", "storm_clockmaker", "blood_surgeon",
    "ash_acolyte", "rust_warden", "mercury_leech", "iron_maiden", "boss_malakor",
    "leech_harvester", "slag_golem", "mire_shaman", "shadow_ravens", "boss_vespera",
    "frost_inquisitor", "volt_automaton", "mirror_fiend", "dark_alchemist", "boss_eclipse",
]

V2_ITEMS = {"cistern_water", "tide_flask", "pitch_oil", "tar_venom"}
V2_CHARS = {"mercury_leech", "mire_shaman", "mirror_fiend"}
V3_ITEMS = {"napalm_keg", "plague_bomb", "storm_cell"}
V3_CHARS = {"storm_clockmaker", "blood_surgeon"}

def main():
    import sys
    only_v2 = "--only-v2" in sys.argv
    only_v3 = "--only-v3" in sys.argv
    incremental = only_v2 or only_v3

    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        page = browser.new_page(viewport={"width": 1024, "height": 640})

        def raster(svg_str, w, h):
            page.set_viewport_size({"width": w, "height": h})
            html = f'<html><body style="margin:0;padding:0;background:transparent;overflow:hidden">{svg_str}</body></html>'
            page.set_content(html, wait_until="load")
            png = page.screenshot(omit_background=True, clip={"x": 0, "y": 0, "width": w, "height": h})
            return Image.open(io.BytesIO(png)).convert("RGBA")

        item_frames = {}
        for item_id in ITEMS:
            out_file = OUT_IMG / f"item_{item_id}.png"
            skip = (
                (only_v2 and item_id not in V2_ITEMS)
                or (only_v3 and item_id not in V3_ITEMS)
            )
            if skip and out_file.exists():
                item_frames[item_id] = Image.open(out_file).convert("RGBA").crop((0, 0, 256, 256))
                continue
            sheet = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
            frames = []
            for f in range(4):
                fr = raster(render_item(item_id, f), 256, 256)
                sheet.alpha_composite(fr, (f * 256, 0))
                frames.append(fr)
            sheet.save(out_file, "PNG")
            item_frames[item_id] = frames[0]
            print(f"Rendered item_{item_id}.png (4-frame sheet)")

        char_frames = {}
        for char_id in CHARS:
            out_file = OUT_IMG / f"char_{char_id}.png"
            skip = (
                (only_v2 and char_id not in V2_CHARS)
                or (only_v3 and char_id not in V3_CHARS)
            )
            if skip and out_file.exists():
                char_frames[char_id] = Image.open(out_file).convert("RGBA").crop((0, 0, 256, 256))
                continue
            sheet = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
            frames = []
            for f in range(4):
                fr = raster(render_char(char_id, f), 256, 256)
                sheet.alpha_composite(fr, (f * 256, 0))
                frames.append(fr)
            sheet.save(out_file, "PNG")
            char_frames[char_id] = frames[0]
            print(f"Rendered char_{char_id}.png (4-frame sheet)")

        if not incremental:
            bg = raster(render_dungeon_bg(), 900, 520)
            bg.save(OUT_IMG / "dungeon_bg.png", "PNG")
            bg.save(SCRATCH_DIR / "simya_dungeon_bg.png", "PNG")
            print("Rendered dungeon_bg.png")

            cover = compose_menu_cover(
                bg,
                char_frames["alchemist"],
                char_frames["boss_eclipse"],
                [item_frames["ember_flask"], item_frames["cistern_water"], item_frames["pitch_oil"], item_frames["rune_catalyst"]],
            )
            cover.save(OUT_IMG / "menu_cover.png", "PNG")
            cover.save(SCRATCH_DIR / "simya_menu_cover.png", "PNG")
            print("Composed menu_cover.png")

            icon = compose_app_icon(char_frames["alchemist"], item_frames["ember_flask"])
            icon.save(OUT_IMG / "app_icon.png", "PNG")
            install_platform_icons(icon)
            print("Composed app_icon.png and installed platform icons")

        browser.close()

    make_contact_sheet(
        [(k, item_frames[k]) for k in ["napalm_keg", "plague_bomb", "storm_cell"]]
        + [(k, char_frames[k]) for k in ["alchemist", "storm_clockmaker", "blood_surgeon"]],
        SCRATCH_DIR / "simya_v3_new_sprites.png",
        cols=3,
    )
    print("Done! Contact sheet saved to", SCRATCH_DIR / "simya_v3_new_sprites.png")

if __name__ == "__main__":
    main()
