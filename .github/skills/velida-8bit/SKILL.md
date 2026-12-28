---
name: velida-8bit
description: Will Velida's 8-bit brand kit for UI design. Use when designing, building or restyling app screens, web pages, components, forms, dashboards or other interfaces, when choosing colours, fonts, icons or logos, or when writing interface copy in his brand.
---

# Velida 8-Bit

A late-80s home computer: a beige case, a dark monitor, amber phosphor and chunky pixels. Most of a screen is calm ground and readable type. The retro feel comes from a few fixed details, so keep it simple.

## Read these first

1. [references/ui-guidelines.md](references/ui-guidelines.md): how the brand works in an interface. This wins on sizes, layout and component rules.
2. [references/brand-book.md](references/brand-book.md): voice, colour meaning, type, icons and logo use. It is written for 1920 x 1080 slides, so read its sizes through the UI guidelines.
3. [references/tokens.json](references/tokens.json): the exact values. Never invent or approximate a colour, font or spacing value.

To see the components working together, open [examples/ui-sample.html](examples/ui-sample.html).

## Set up a project

1. Copy `assets/css/velida-8bit-ui.css` and `assets/fonts/` into the app's static folder as sibling `css/` and `fonts/` folders. Apps must not link to files under `.github/` at runtime.
2. Copy the logos, icons or avatar the screen needs from `assets/`. Use them as they are, and never redraw them.
3. Keep `assets/licenses/` with the fonts wherever they ship.
4. Reuse the stylesheet's `.v8-*` classes and CSS variables. If the project has Tailwind or a component library, point its theme at these variables instead of keeping its default look.

## Rules that always apply

- No curves, gradients, blurred shadows, glows or scanlines.
- `amber` is the brand colour. On a light ground, amber text is `amber-ink`, never `amber`.
- Text on amber is `on-amber`. Text on grape, teal, moss or coral is `on-block`, never white.
- Pixelify Sans is for headings and big numbers only. IBM Plex Sans is the reading face. IBM Plex Mono is for labels and code.
- Every screen works in both themes, at phone width, with a keyboard, and with reduced motion.

## Before you finish

Go through the checklist at the end of `references/ui-guidelines.md`.
