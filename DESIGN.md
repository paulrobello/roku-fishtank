---
name: Reef Tank Guide
description: A tide pool field guide for a Roku reef screensaver, set in deep water and on paper with roman serif headings.
colors:
  deep-water: "#072b36"
  reef-mint: "#b0efd9"
  foam: "#eef6ec"
  paper: "#f3f2e9"
  ink: "#102e35"
  muted: "#48645e"
  line: "#b6c7be"
  shell-coral: "#f7ab86"
  button-ink: "#143d37"
  button-hover: "#e6f9e9"
  focus-flame: "#f17742"
typography:
  display:
    fontFamily: "Georgia, 'Times New Roman', serif"
    fontSize: "clamp(5.2rem, 9.6vw, 9rem)"
    fontWeight: 400
    lineHeight: 0.77
    letterSpacing: "-0.078em"
  headline:
    fontFamily: "Georgia, 'Times New Roman', serif"
    fontSize: "clamp(2.7rem, 5vw, 5rem)"
    fontWeight: 400
    lineHeight: 1.03
    letterSpacing: "-0.06em"
  title:
    fontFamily: "Georgia, 'Times New Roman', serif"
    fontSize: "clamp(2.1rem, 3.6vw, 3.8rem)"
    fontWeight: 400
    lineHeight: 1.08
    letterSpacing: "-0.055em"
  body:
    fontFamily: "ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: 1.6
  lead:
    fontFamily: "ui-sans-serif, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif"
    fontSize: "1.12rem"
    fontWeight: 400
    lineHeight: 1.6
  label:
    fontFamily: "ui-monospace, SFMono-Regular, Consolas, monospace"
    fontSize: "0.72rem"
    fontWeight: 650
    lineHeight: 1.5
    letterSpacing: "0.11em"
rounded:
  badge: "2px"
  key: "4px"
  plate: "5px"
  card: "6px"
  pill: "100px"
  hero-plate: "120px 8px 8px 8px"
spacing:
  md: "16px"
  lg: "24px"
  control: "44px"
components:
  button-primary:
    backgroundColor: "{colors.reef-mint}"
    textColor: "{colors.button-ink}"
    rounded: "{rounded.pill}"
    padding: "10px 20px"
    height: "44px"
  button-primary-hover:
    backgroundColor: "{colors.button-hover}"
    textColor: "#123931"
  button-secondary:
    backgroundColor: "transparent"
    textColor: "{colors.foam}"
    rounded: "{rounded.pill}"
    padding: "10px 20px"
    height: "44px"
---

# Design System: Reef Tank Guide

## Overview

**Creative North Star: "The Tide Pool Field Guide"**

The guide is a nature guide carried to the water's edge. Its cover is deep water, its inner pages are paper, and its labels are the small plain captions a field guide prints under each plate. The reef itself supplies all the color that matters; the page around it stays quiet so the photographs read.

Its manner is calm, handmade and plain-spoken (Paul Robello, 2026-12-08). Nothing moves, nothing is layered in shadow, and every band of the page is one flat color. The type is large, close-set and unhurried: a roman serif for what the page has to say, the reader's own system sans for how to do it, and small monospace labels for what things are called. It should feel written by the one person who made the screensaver, for someone holding a remote in the other hand.

**Key Characteristics:**
- Flat bands of color, one per section: deep water, paper, deep water again.
- One accent, Reef Mint, that only marks: an accent word, the fish mark, the main button.
- Roman serif headings at display sizes, with tight tracking and a single mint accent word.
- System fonts only: serif headings, sans body, monospace labels. Nothing is downloaded.
- Real plates from the product, captioned in the style of a field guide.
- Remote keys shown as key caps, steps numbered in monospace.

## Colors

A short, cool palette: one dark water tone, one pale accent, and a paper-and-ink pair for reading, with coral kept for numbering only.

### Primary
- **Reef Mint** (#b0efd9): the only color that marks anything. It colors the accent word in each heading, the fish mark in the header, and the fill of the main button. On paper it does not appear.

### Secondary
- **Shell Coral** (#f7ab86): the leading-zero numbers of the setup steps, and nothing else.

### Neutral
- **Deep Water** (#072b36): the page background, and with it the header, the cover, the closing section and the footer.
- **Foam** (#eef6ec): all text on Deep Water. The cover introduction is a shade softer (#e1eae8), captions on Deep Water a paler mint-white (#d9efe6), and footer text a gray-green (#c4d9d3).
- **Paper** (#f3f2e9): the settings section, where the reading happens.
- **Ink** (#102e35): all text on Paper.
- **Muted** (#48645e): secondary text on Paper: the aside's lead-in, captions, and count labels.
- **Line** (#b6c7be): the one-pixel rules between rows on Paper. Hairlines on Deep Water are a lighter water tone (#46626a).

### Named Rules
**The One Accent Rule.** Reef Mint marks; nothing else does. Use it for one accent word per heading, the fish mark and the primary button. Shell Coral is reserved for step numbers.

**The Two Papers Rule.** Every section is either Deep Water with Foam text or Paper with Ink text. A third background color does not exist.

## Typography

**Display Font:** Georgia (with Times New Roman, serif)
**Body Font:** the system sans-serif (ui-sans-serif, with -apple-system, BlinkMacSystemFont, Segoe UI)
**Label/Mono Font:** the system monospace (ui-monospace, with SFMono-Regular, Consolas)

**Character:** A bookish serif carries the headings and the reader's own sans carries the instructions, so the page reads as written rather than designed. Small monospace labels, set wide and uppercase, do the naming.

### Hierarchy
- **Display** (400, clamp(5.2rem, 9.6vw, 9rem), line-height 0.77, tracking -0.078em): the cover title only. Two lines, the second word in Reef Mint.
- **Headline** (400, clamp(2.7rem, 5vw, 5rem), line-height 1.03, tracking -0.06em): section openings and the closing line, on Deep Water or on Paper.
- **Title** (400, clamp(2.1rem, 3.6vw, 3.8rem), line-height 1.08, tracking -0.055em): the title of each settings chapter. A smaller fourth level (1.6rem, tracking -0.035em) names a sub-step inside a chapter.
- **Lead** (400, 1.12rem, line-height 1.6): the one sentence under a heading that says what to do first.
- **Body** (400, 17px, line-height 1.6): everything explanatory. The root size drops to 16px below 820px. Rows inside an open setting use 0.95rem.
- **Label** (650, 0.72rem, line-height 1.5, tracking 0.11em, uppercase): plate captions, chapter numbers and names. Count labels beside a setting's name use the same size at weight 500.

### Named Rules
**The Roman Heading Rule.** Headings are always roman. An accent word differs by color alone, never by slant (settled 2026-12-08).

**The 11px Floor Rule.** No functional text is smaller than 11px (settled 2026-12-08). Labels sit at 0.72rem, which is 11.5px at the small root size.

## Layout

The page is a stack of full-width bands, each holding one centered column (min(1220px, the viewport less clamp(40px, 9vw, 148px))). Inside a band the content splits two ways:

- The cover gives roughly one part to the title and introduction and two parts to the plate (0.86fr and 1.57fr), with a gap of clamp(25px, 5vw, 85px).
- Setup is two equal columns: steps on the left, a plate on the right.
- Settings is a narrow sticky contents list beside the chapters (1fr and 2.1fr), with a gap of clamp(30px, 8vw, 140px). Chapters are about 75 characters wide.
- The closing band sets a headline and a short paragraph on the left and two stacked buttons on the right.

Line lengths are capped by character count: 35 characters for the cover introduction (43 on phones), 30 for the aside's lead-in, 56 for the closing paragraph.

Vertical rhythm comes from a few sizes: 16px between steps, 24px above an inline plate, 44px between chapters, and clamp() ranges of roughly 42–96px for the padding above and below a band.

Below 820px the root size drops and the gaps narrow. Below 680px every two-column layout stacks, the cover title loses its forced line break, and the closing buttons sit side by side and wrap.

## Elevation & Depth

This system has no depth effects. There are no shadows, no gradients and no transitions anywhere in the stylesheet. Depth comes from tone alone: the page alternates Deep Water and Paper bands, and a one-pixel hairline (#46626a) or rule (Line) separates what sits inside a band.

### Named Rules
**The Bands-Only Rule.** Surfaces are flat. One section, one flat color. Never lift a surface with a shadow or a gradient (settled 2026-12-08).

## Shapes

Actions are pills (100px radius). Small things get small corners: 2px for the chips that mark a setting Default or Beta, 4px for key caps, 5px for photographs, 6px for the detail-preset card and 8px for the store icon. The cover plate alone carries one sweeping 120px corner at its top left, with 8px corners elsewhere. Everything else is square, held together by one-pixel lines.

## Components

Quiet and sure: present and legible, never the subject.

### Buttons
- **Shape:** a pill (100px radius), never below 44px tall.
- **Primary:** Reef Mint fill with dark teal text (Button Ink #143d37), padding 10px 20px, 0.9rem at weight 700. One per band at most: "Install free on Roku" on the cover, "Star on GitHub" at the close.
- **Hover / Focus:** the primary button pales to #e6f9e9 with #123931 text. The secondary button is transparent with a one-pixel border (#80a29d) and Foam text, and takes the same hover. Focus on any link or control is a 3px Flame outline (#f17742) offset 4px.
- **Icons:** an arrow may follow the label, separated by two spaces.

### Key Caps
- **Shape:** a 4px radius box with a one-pixel border (#76929a) whose bottom edge is 2px, so it reads as a key. System monospace at 0.77em, weight 600, padding 0.08em 0.35em. Used for every remote key: OK, Back, and the arrows.

### Labels and Captions
- **Style:** system monospace, 0.72rem, weight 650, tracking 0.11em, uppercase. On Deep Water captions are #d9efe6; on Paper they are Muted. The plate number is bold, then a gap, then the plate's name.
- **Chapter labels:** the same label in Moss (#436c5a), in the form "01 / THE BASELINE". The numbers match the contents list.

### Setting Rows
- **Style:** each setting is a two-column row: the name (minmax(100px, 0.85fr), weight 700) and what it does (minmax(0, 2.6fr)), 15px apart, opened by a one-pixel Line rule, padded 13px top and bottom.
- **Chips:** a setting may be marked Default or Beta with a chip under its name: Moss background (#d7e8cd), 2px radius, monospace 0.72rem uppercase, padding 3px 7px.

### Preset Card
- **Corner Style:** 6px radius.
- **Background:** a pale sage (#e7ece1) that sits slightly below the Paper.
- **Internal Padding:** 4px 17px, so the rows inside keep their rules.

### Disclosures
- **Style:** a settings group opens from a summary row closed by a one-pixel rule. The summary is weight 750 in Deep Green (#164939), padded 15px 0, with its control count in monospace at the right. Rows inside use 0.95rem and rules of #ccd8cc.

### Notes
- **Style:** a short aside with a 3px left rule (#648575) on a sage background (#e3e9df), padding 9px 15px, at 0.95rem. Square corners.

### Navigation
- **Style:** the header shows the fish mark in Reef Mint beside "Reef Tank" (1.1rem, weight 750, tracking -0.04em), and links at 0.87rem with no underline until hover (underline offset 4px).
- **Contents list:** one row per chapter, weight 600, opened by a one-pixel Line rule, padded 9px, with its number in monospace (#497465) 13px before the name.

### Steps
- **Style:** a numbered list with a hanging indent of 37px. Each number is leading-zero monospace (0.74rem, weight 500) in Shell Coral. Steps sit 16px apart.

### Plates
- **Style:** photographs have 5px corners; the cover plate has its single 120px corner. A caption follows below, 10px under the image. Every plate is a capture of the product from `docs/guide-media/`.

## Do's and Don'ts

### Do:
- **Do** keep every section one flat band, Deep Water or Paper, and separate with one-pixel lines.
- **Do** use Reef Mint only to mark: one accent word, the fish mark, the main button.
- **Do** keep headings roman and tell an accent word by its color.
- **Do** keep functional text at 11px or larger.
- **Do** show the real reef: captures from `docs/guide-media/`, captioned as plates.
- **Do** name remote keys as key caps and number setup steps with the monospace counters.

### Don't:
- **Don't** use Roku's brand look: no Roku purple and no Roku logos (confirmed 2026-12-08).
- **Don't** fall into the generic site look: gradient heroes, glass cards, purple glows, emoji or numbered feature cards (confirmed 2026-12-08).
- **Don't** turn the guide into a dashboard: tables of specifications, status badges or admin-panel styling in place of explanation. The Default and Beta chips are the only chips (confirmed 2026-12-08).
- **Don't** set a heading in italic (confirmed 2026-12-08).
- **Don't** add a shadow, a gradient or a transition. See the Bands-Only Rule.
- **Don't** put a payment or an account between the reader and a setting. Reef Tank is free.
