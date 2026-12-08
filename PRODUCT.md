# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

People who installed Reef Tank from the Roku Store and want their tank right within a few minutes: setup, the settings that change the look, and a fix when something looks wrong. Paul Robello confirmed this as the first audience on 2026-12-08. Beta testers and people still deciding whether to install are secondary.

## Product Purpose

Reef Tank is a screensaver channel for Roku: a painterly reef whose fish swim, school, hide and turn on their own, with a day-and-night cycle timed to the viewer's location. It was built to replace Roku's "Aquatic Life" screensaver, which Roku removed on 2026-12-01. The guide site's job is to take a new owner from install to a tank they like, and to explain every setting in plain words.

## Positioning

Fish and reef life animated by code from seeded rigs, not looped video or sliding photo cutouts, running on a Roku player, and free.

## Operating Context

- The screensaver is a SceneGraph channel that runs on Roku players and TVs. People install it from the Roku Store; beta builds are sideloaded.
- Settings are changed with the remote only. A change saves as it is made and shows on the next launch, or at once in Preview.
- The guide site is the `docs/` folder, published as static HTML and CSS with no build step at paulrobello.github.io/roku-fishtank. The README points people to it from a phone or a computer.
- Inferred from the guide's copy and not confirmed: the guide is read on a phone or laptop while the TV is across the room, which is why its steps name remote keys (OK, Back, the D-pad).

## Capabilities and Constraints

- Detail presets (Potato, Low, Normal, High), Tank Life controls for each creature and effect, night mode with a solar location, camera drift, a background clock, and on-device reports (Launch report and Motion report).
- Store certification caps the package at 4,000,000 bytes. Measured on the reference Roku Ultra 4850X at Normal detail: 60 fps by day, 56 at night (README).
- Guide pages keep functional text at 11px or larger (settled on 2026-12-08).
- No surface ripple. Paul ruled it out on 2026-11-04, and on 2026-12-08 had its empty scene layer, its art and its tooling removed for good.

## Brand Commitments

Paul Robello confirmed all four as binding on 2026-12-08.

- The name "Reef Tank" and the yellow tang mark.
- Free, always: every setting is free, and the only asks are the GitHub star and the coffee link.
- Independent, by Paul Robello, named on the site.
- The day-and-night reef imagery used as the guide's plates.
- From the PRD's 2026-11-04 decisions: no Roku logos or branding anywhere.

## Evidence on Hand

- Plate captures in `docs/guide-media/`: day, dusk, night, high detail, fish behavior, the settings screen, and the Roku Store icon.
- A day-and-night video on YouTube, linked from the README.
- Performance and fidelity measurements in `docs/perf.md` and `docs/fidelity/`.
- No testimonials, reviews, user counts or ratings are on hand. Do not invent any.

## Product Principles

1. A new owner reaches a tank they like without changing anything. Every other choice is optional.
2. Say what a setting does to the tank, not how it is built.
3. Show the real reef: captures from the product, never stock images or invented screenshots.
4. Free is the whole offer. Nothing on the site makes a payment or an account a condition.
5. The tank is watched from ten feet and the guide is read in the hand. Each gets its own wording.
