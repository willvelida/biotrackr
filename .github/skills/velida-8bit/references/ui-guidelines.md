# Velida 8-Bit in user interfaces

The brand book was written for slides viewed from across a room. This file adapts it for screens viewed up close. Colour values, fonts, icons, logos and voice come straight from the kit. The sizes, states and control rules here are derived for UI and are not part of the original kit.

## Slide rules that do not carry over

| Brand book says | In a UI |
|---|---|
| 1920 x 1080 fixed frame | Fluid layout from 320px wide |
| 96px margin | Gutter of 16px on phones, 32px from 768px, 64px from 1200px |
| 8px design pixel | 4px step |
| 4px stroke, 8px shadow | 2px stroke, 4px shadow |
| Body 32px, 24px floor | Body 16px, 12px floor (see Type) |
| Icons at 48px or 96px only | 12, 24, 48 or 96px, always a whole multiple of the 12 x 12 grid |
| One idea per slide, bullets under 15 words | One primary action per view, with copy as short as it can be |
| Speaker notes, source footers, `WORLD`, `LEVEL SELECT` | Not applicable, except as described under Voice |

Everything else still applies: left alignment, square or notched corners, the colour meanings and the type roles.

## Type

| Role | Class | Font | Size / line height |
|---|---|---|---|
| Landing page hero (uppercase, rare) | `.v8-display` | Pixelify Sans 700 | 40-64px / 1 |
| Page heading with amber marker | `.v8-h1` | Pixelify Sans 600 | 28-32px / 1.15 |
| Section heading | `.v8-h2` | Pixelify Sans 600 | 24px / 1.2 |
| Sub-heading | `.v8-h3` | IBM Plex Sans 600 | 18px / 1.35 |
| Lead | `.v8-lead` | IBM Plex Sans 400 | 20px / 1.4 |
| Body | default | IBM Plex Sans 400 | 16px / 1.5 |
| Secondary | `.v8-small` | IBM Plex Sans 400 | 14px / 1.45 |
| Field label, eyebrow, tag, table header | `.v8-label`, `.v8-eyebrow` | IBM Plex Mono 600, uppercase, +0.08em | 12px / 1.2 |
| Code | `.v8-code pre` | IBM Plex Mono 400 | 14px / 1.5 |

- Never set Pixelify Sans below 20px or use it for sentences, because it stops being readable.
- Use 16px in form fields so phones do not zoom in on focus.
- Sentence case for headings, buttons and body text. Uppercase only for `.v8-display`, labels, eyebrows, tags and table headers.

## Colour in a UI

- **Ground:** `bg` for the page and `bg-raised` for panels and fields.
- **Monitor:** add `.v8-on-screen` to a top bar, hero or empty state. It remaps the text, link and focus tokens so children work without changes.
- **Actions:** one amber primary button per view. Everything else is a default button.
- **Status:** the kit has no status tokens, so use these fills with `on-block` text and always add a word or icon:
  - Danger or failed: `coral`
  - Success or done: `moss`
  - Information or in progress: `teal`
  - Needs attention or new: `amber`
- **Categories:** `grape`, `teal`, `moss` and `coral` also label categories. Use at most three block colours per view, and don't make one colour mean two things on the same screen.
- **Charts:** use block colours in a fixed order, label series directly, and never rely on hue alone.

### Contrast traps in the kit's palette

These are measured values, so don't work around them by eye.

- `outline` is 1.1:1 on `bg` in the dark theme. It's fine for panels, but controls must use `--ui-border`, which is `ink` in light and `ink-muted` in dark.
- `focus` is 1.0:1 on `screen` in the light theme. `.v8-on-screen` already switches it to `amber`, so always use that class on monitor surfaces.
- `amber` (1.5:1) and `coral` (2.0:1) on the light `bg` fail as text or as the only edge of a control. Filled controls need their pixel edge, and error text stays `ink`.
- `line` (1.5:1) is decorative only.

## Shape and depth

- Controls use the pixel edge from the stylesheet: a `box-shadow` on four sides that leaves a notched corner.
- Don't use `clip-path` on anything focusable, because it cuts off the focus ring. Tiles and tags use it because they aren't focusable.
- At most one resting hard shadow per view, on a hero panel (`.v8-panel--hero`) or a dialog.
- Never put tiles inside tiles.

## Components

| Need | Use | Notes |
|---|---|---|
| Button | `.v8-btn`, `--primary`, `--danger`, `--ghost` | Add an icon only if it helps recognition. Use `disabled` only with a nearby reason. |
| Text field, select, textarea | `.v8-field` > `.v8-label` + `.v8-input` + `.v8-hint` | Always a visible label, never only a placeholder. |
| Validation | `aria-invalid="true"` + `.v8-error` linked by `aria-describedby` | Say how to fix it. |
| Checkbox, radio | `.v8-choice` > `.v8-check` | Checkbox shows a square, radio a diamond. |
| Site header | `.v8-topbar.v8-on-screen` + `.v8-nav` | Mark the current page with `aria-current="page"`. |
| Tabs | `.v8-tabs` > `.v8-tab` | `aria-selected` shows the amber state. Add arrow-key handling. |
| Panel | `.v8-panel` | The default container. |
| Stat or category block | `.v8-tiles` > `.v8-tile` | Title of 4 words or fewer. Coloured fills mean something. |
| Status label | `.v8-tag` | One to three words, at most one per item. |
| Message | `.v8-alert`, `--danger`, `--success`, `--info` | Status lives in the icon block. No coloured left borders. |
| Table | `.v8-table-wrap` > `.v8-table` | The wrapper scrolls on phones. Give it `role="region"`, `aria-label` and `tabindex="0"`. No zebra stripes or vertical rules. |
| Percentage | `.v8-meter` | Ten cells, rounded to the nearest 10%, with `role="meter"`. Only for parts of a whole. |
| Code | `.v8-code` | Always on `screen`. Spans: `.k` `.s` `.t` `.f` `.c`. |
| Modal | `<dialog class="v8-dialog">` + `.v8-dialog__name` | Use `showModal()` so focus and Escape work. |
| Loading | `.v8-cursor.v8-blink`, or `aria-busy="true"` on a button | No spinners. |

If a component is missing, build it from the same tokens, 2px edge, square corners and states. Don't import another library's look.

## States

No animated transitions. States change instantly, like old hardware.

- **Hover:** default buttons fill `amber`. Primary and danger buttons fill `ink` with `bg` text. Links fill `amber`.
- **Pressed:** move 2px down and right.
- **Focus:** 3px solid `focus` with a visible 3px gap, on every interactive element, never removed.
- **Disabled:** transparent fill, `ink-muted` text, `line` edge.
- **Selected:** `amber` fill with `on-amber` text.
- **Motion:** only the cursor blinks, and only when reduced motion isn't requested.

## Layout

- Left-aligned, always. Nothing is centred except an avatar or QR code.
- Use spacing tokens: `space-1` 8, `space-2` 16, `space-3` 24, `space-4` 32, `space-6` 48, `space-8` 64. Use 4 and 12px only inside components.
- Content maxes out at 1280px (`.v8-shell`), with reading text at about 40em.
- Build mobile first. Grid and flex children that hold tables or code need `min-width: 0` or `minmax(0, 1fr)`, or the page will scroll sideways.
- Touch targets are 48px on coarse pointers and 40px otherwise (handled by `--ui-control`).

## Theming

Both themes share one palette. The stylesheet follows the system setting, and `data-theme="light"` or `"dark"` on `<html>` overrides it. Persist a user's choice if the app offers a switch.

## Icons and images

- Use the mask classes so icons take the text colour: `<span class="v8-icon v8-icon--gear" aria-hidden="true"></span>`. They work on any ground and in both themes.
- Available: play, heart, key, shield, gear, agent, cloud, terminal, warning, check, cross, coin. Use `cross` for close.
- For a missing icon such as menu or search, draw it on the same 12 x 12 grid in one colour with no anti-aliasing and `shape-rendering="crispEdges"`. Don't mix in Lucide, Heroicons or emoji.
- An icon-only button needs an `aria-label`.
- Logos: `wordmark-ink.svg` on light `bg`, `wordmark-paper.svg` on `screen` and dark `bg`, minimum height 32px. `monogram.svg` works on any ground and suits favicons. Don't pixelate third-party logos.
- The `-ink` icon files are invisible on the dark `bg`, so prefer the mask classes.
- Show pixel images at whole-number scales with `.v8-pixelated`.

## Voice in the interface

- Speak to "you" in plain, friendly language. Use "I" only for Will's own personal pages.
- Buttons say what happens: "Save settings", not "Submit".
- Errors say what went wrong and how to fix it, with no jokes.
- Game vocabulary is seasoning. Use at most one phrase per view, and only in moments like a landing hero, empty state or 404. Never put it in navigation, form labels, errors, or anything about money, security or deleting data.
- No emoji. Use the pixel icons.
- Never ship made-up numbers or quotes as if they were real. Label placeholder data.

## Checklist

- [ ] All colours, fonts and spacing come from tokens, with no stray hex values or default library styles.
- [ ] Checked in both themes at 320px, 768px and 1280px, with no sideways page scroll.
- [ ] Text is at least 4.5:1, and control edges, icons and focus rings at least 3:1, on their actual ground.
- [ ] Every interactive element works by keyboard and has a visible focus ring.
- [ ] Status never relies on colour alone.
- [ ] One primary action and at most one resting hard shadow per view.
- [ ] No curves, gradients, blur, animated transitions or emoji.
- [ ] Pixelify Sans is only on headings and big numbers, at 20px or larger.
- [ ] Fonts load from the app's own static folder, with their licences.
