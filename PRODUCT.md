# Product

<!-- impeccable:product-schema 1 -->

## Platform

Flutter package (Dart SDK ^3.8.0), consumed by forkable-derived apps.

## Users

Developers of forkable-derived Flutter apps (README: "forkable-derived apps"; khel-service melos workspace lists commons as a shared package). End-user audience: UNCONFIRMED: owner to fill.

## Product Purpose

Shared atomic widgets and design-system pieces (buttons, inputs, feedback, typography, stat cards, badges, bottom sheet, phone input, section header) plus network/auth helpers, so forkable-derived apps do not rebuild them. Success: UNCONFIRMED: owner to fill.

Owner decision 2026-12-12: `commons` is the WIDGETS stack (UI atoms, theme presets, charts such as the rose chart, shared with overrides so each app keeps its look). Features (login/SSO, offline sync, searchable lists and filters, JSON-driven dynamic widgets) live in `forkable`, the feature stack. A change only one app needs is overridden in that app, never forked into commons. All consumers pin the same commons tag.

## Non-goals

PROPOSED (inferred from docs/plans/hardware-theme-plan.md, status DEFERRED): a default hardware theme layer is not in scope yet; app-specific pieces (e.g. piano painter, chord diagram, HUD content) stay in the consuming app, only generic pieces go to commons; owner to confirm. Further non-goals: UNCONFIRMED: owner to fill.

## Product Principles

Stated in the repo: widgets that would collide with material exports carry an `App` prefix so no import aliases or `hide` clauses are needed. Further principles: UNCONFIRMED: owner to fill.
