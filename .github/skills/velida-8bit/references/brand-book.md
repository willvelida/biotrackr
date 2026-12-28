Velida 8-Bit is the slide system for Will Velida's conference talks on platform engineering, AI agents and cloud-native .NET. It looks like a home computer from the late 80s: a beige case, a dark monitor, amber phosphor and chunky pixels. Keep it **simple**. Most of each slide is calm ground and type. The retro feel comes from a few fixed details: the pixel display face, the amber cursor marker, square bullets, notched corners and a hard pixel shadow. Effects add nothing.

Slides are authored at **1920 × 1080**. Every size in this system is a multiple of the 8px design pixel (`px`).

## Content fundamentals

**Voice.** First person, conversational, a little self-deprecating. Will speaks to developers as a peer who has shipped the thing he's describing ("Everything I show you today runs in production"). Real examples beat abstractions: Biotrackr, real file names, real control IDs (ASI01–ASI10), real numbers with sources.

- Use "I" for what Will built or believes, and "you" for what the audience can do on Monday morning.
- Humour lives in one line, not a whole slide: "Former rugby player (now I get my injuries through on-call)", "WARNING: THIS TALK MAY CONTAIN MY OWN OPINIONS…". Memes and screenshots are welcome as full-bleed images on a `screen` slide.
- Slides carry the claim, and speaker notes carry the explanation. Bullets stay under 15 words each.
- Always cite data in `.v8-source` at the slide foot, with a URL a person could type.
- No emoji on slides. Use the pixel icons.

**Casing.**
- UPPERCASE: talk title, section titles, statement slides, eyebrows, tags and table headers.
- Sentence case: content-slide headings ("Failure modes taxonomy"), body, tiles, tables.
- Product names keep their own casing: Microsoft Agent Framework, Entra Agent ID, AGENTS.md, .NET.

**Game vocabulary.** It gives the talk its structure, so it is used sparingly and only where the words are true:
- `WORLD 01 / 04` labels sections, on dividers and in eyebrows.
- `LEVEL SELECT` is the agenda.
- `PRESS START` appears on the title slide or the start screen only. The start screen (an alternative title) also uses `1P`, `TIME`, `STAGE` and `CREDIT`, each filled with real details: speaker, slot length, session and one talk.
- `DEMO 1 OF 2` marks demos.
- `THANKS FOR PLAYING` and `GAME OVER? CONTINUE` appear on the end slide only.
- Never more than one game phrase per slide, and never in the content itself. Write "Prompt injection", not "Boss level: prompt injection".

## Visual foundations

**Colour.** Two themes share one palette. **Case (light)** is the default for venues with bright rooms. **CRT (dark)** suits dark halls and streams.
- Ground: `bg`. Panels on it: `bg-raised`. Text: `ink`, secondary text `ink-muted`.
- `screen` is the monitor: section dividers, statements, demos, the end slide, the title slide's right panel and every code window. Text on it is `on-screen` and `on-screen-muted`. In the CRT theme `screen` is almost `bg`, so dividers are recognised by their 112px type and the progress strip.
- `amber` is the brand. Use it for the cursor marker, highlights, progress, code keywords and the code-window title bar. Text on amber is `on-amber`. On the light ground, amber text is `amber-ink`, never `amber`.
- `grape`, `teal`, `moss` and `coral` are the **block colours**, carried over from the earlier purple/teal/olive/coral decks. They mean category only. Pick what each means in a talk's first diagram and keep it. `coral` defaults to risks and failures. Text on any block is `on-block`, never white. Use at most three block colours per slide.
- `outline` draws the 4px sprite outline that every tile, table, code window and dialog box has. `line` is for decorative row dividers only.
- Keep pairs at 4.5:1 or better. Every text token's usage note gives its ratio.

**Type.** Three faces, all free under the OFL.
- **Pixelify Sans** (`--font-pixel`) for `title` (128), `section` (112), `heading` (64), `statement` (56/96) and meter values. Bold 700 for uppercase display text, 600 for sentence-case headings. Never use it for body text.
- **IBM Plex Sans** (`--font-sans`) for `lead` (40), `body` (32) and `small` (24). It is the readable voice. 24px is the floor for anything an audience must read.
- **IBM Plex Mono** (`--font-mono`) for `label` (22, uppercase, +0.08em), `code` (26) and `source` (18, the only text allowed below 24px).

**Layout.**
- `margin` (96px) safe area on all sides.
- Eyebrow above the heading with a `space-2` gap. Heading to body `space-6`. Major blocks `space-8`. Tiles and table cells `space-3`.
- Left-aligned, always. Nothing is centred except the avatar column and the QR.
- One idea per slide. If a slide needs two highlights, it is two slides.

**Shapes and depth.**
- No curves. Corners are square (`radius-none`) or notched by one pixel step (`notch` = 8px, `notch-sm` = 4px) using `.v8-notch`.
- One hard shadow per slide at most: `shadow-pixel` on the hero object, or `shadow-pixel-amber` on the one thing the slide is about. Never blur a shadow, and never use gradients.
- Bullets are 16px squares. Arrows are the `play` icon.

**Motion.** Only the cursor blinks (`.v8-blink`, a 1.06s step blink, and only when reduced motion is not requested). In PowerPoint, use no transitions, or a 0.3s Fade at most. No scanlines, glow or CRT curvature: projectors turn them into moiré and they cut contrast.

**Images.** Screenshots and memes go full-bleed on `screen`, or inside a `.v8-frame` (4px outline, amber pixel shadow). Hand-drawn Excalidraw diagrams still fit: draw boxes in the block colours with 2–4px black strokes and set the diagram font to IBM Plex Sans.

**Focus.** For web pages built on the kit, focus rings use `focus`: 3px solid with a 3px offset.

## Iconography

Twelve original icons drawn on a 12 × 12 grid with `shape-rendering: crispEdges`: play, heart, key, shield, gear, agent, cloud, terminal, warning, check, cross, coin. Each comes in `-ink` (`#17181D`, for `bg` and block fills) and `-paper` (`#EDE9DD`, for `screen`). Render them at 48px (4px per icon pixel) or 96px (8px per icon pixel), never at sizes in between, and set `image-rendering: pixelated` on raster copies. To add an icon, draw it on the same 12 × 12 grid with one ink and no anti-aliasing.

Third-party logos (Azure, GitHub, OpenAI and so on) stay as their owners publish them. Never pixelate a company's logo.

## Logo and avatar

- `wordmark-ink.svg` / `wordmark-paper.svg`: WILL VELIDA in custom 5 × 7 pixel letters, followed by an amber cursor block. Use the ink version on `bg` and the paper version on `screen`. Minimum height 32px.
- `wordmark-stacked-*`: the two-line version, for square spaces.
- `monogram.svg` / `.png`: amber WV on a `screen` tile with a cursor underline. It works on both grounds. Use it in footers (32px), on dividers (64px) and as the social avatar.
- `avatar-pixel.png`: a 44 × 58 pixel portrait made from the LEGO-head photo, with the branded base cropped out. Show it at whole-number scales (8px per pixel = 352 × 464) on `screen`. `avatar-pixel-screen.png` comes with its own `screen` ground.

## Using it in PowerPoint

Install Pixelify Sans, IBM Plex Sans and IBM Plex Mono from Google Fonts. Then, in **File › Options › Save**, turn on **Embed fonts in the file**, because venue laptops won't have them.

| Theme slot | Case (light) | CRT (dark) |
|---|---|---|
| Text/Background – Dark 1 | `ink` #17181D | `screen` #060709 |
| Text/Background – Light 1 | `bg` #ECE8DE | `ink` #ECE8DC |
| Dark 2 / Light 2 | `screen` #14161B / `bg-raised` #F7F5EF | `bg` #0F1115 / `bg-raised` #191C22 |
| Accent 1 | `amber` #FFB000 | `amber` #FFB000 |
| Accent 2–5 | `grape` #A88DEB, `teal` #3FBDB5, `moss` #A3C858, `coral` #F2875F | same |
| Accent 6 | `ink-muted` #5A564D | `ink-muted` #A39F94 |
| Hyperlink | `amber-ink` #8A5800 | `amber` #FFB000 |

Theme fonts: Headings = Pixelify Sans, Body = IBM Plex Sans. A 16:9 PowerPoint slide is 960pt wide, so 1px here = 0.5pt. For shapes, set Line to 2pt (the 4px `stroke`) in `outline`, with no rounded corners. For a pixel shadow, use Outer shadow with 0 blur, 5.7pt distance at 45° (8px across and down), 0% transparency.
