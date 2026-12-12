# Design & Mathematical Rules

> Review this file before making any UI or styling change.

## 1. The 8-Point Spatial Grid
- **Base unit:** `8px` (`0.5rem`), with `4px` allowed only for tight internal micro-spacing.
- **Scale:** `4, 8, 12, 16, 24, 32, 48, 64, 96` (`--space-1` through `--space-16`).
- **Optical Containment Rule:** Inner padding must be $\le$ outer gaps ($\text{Padding}_{\text{inner}} \le \text{Gap}_{\text{outer}}$) so related items never visually bleed together.

## 2. Modular Type Scales & Font Restraint
- **Ratio:** Minor Third ($r = 1.200$) from `16px` base: `11.1, 13.3, 16.0, 19.2, 23.0, 27.6, 33.2px`.
- **Line-Height Inverse Rule:**
  - Body text (`14–16px`): `1.5` (`24px` line-height on `16px` text).
  - Headings (`23–33px`): `1.15` to `1.2`.
- **Optimal Measure:** Prose blocks constrained to `45ch–75ch` (`max-width: 60ch–65ch`).
- **Font Restraint:** Limit to 1–2 font families (clean sans-serif for UI/headings + monospace for IDs, OTPs, scores, and metrics). Avoid generic defaults (`Inter`, `Roboto`, `Space Grotesk`, `Poppins`).
  - **Chosen Pairing:** `Bricolage Grotesque` (UI & optical-size display) + `Chivo Mono` (tabular amounts & metrics).

## 3. Concentric Border Radius & Elevation
- **Formula:** $R_{\text{outer}} = R_{\text{inner}} + \text{Padding}$
- **Crisp & Architectural Geometry:**
  - `--radius-card: 12px` (outer cards)
  - `--radius-panel: 8px` (nested sub-panels)
  - `--radius-inner: 4px` (buttons, inputs, chips, badges)
- **Elevation:** Subtle ambient dark shadows (`--shadow-card: 0 8px 24px rgba(0, 0, 0, 0.35), 0 1px 2px rgba(0, 0, 0, 0.25)`) paired with `1px` crisp borders.
- **Density:** Compact & dense (`16px` outer gaps, `16px` inner card padding so $\text{Padding}_{\text{inner}} \le \text{Gap}_{\text{outer}}$).

## 4. Color Proportion (Obsidian & Indigo-Amber)
- **60% Primary Surface:** `#0D0E12` Obsidian canvas.
- **30% Secondary Surface & Text:** `#161820` / `#1E212B` elevated surfaces, `#282C3A` 1px borders, `#F3F5F8` primary text, `#9BA3B4` / `#6B7280` secondary/muted text.
- **10% Accent & Semantic:** `#6366F1` Indigo primary accent, `#22C55E` Green (income/budget safe), `#EF4444` Red (expense/over-budget), `#F59E0B` Warm Amber (caution/highlights).

## 5. Contrast & Luminance (WCAG)
- Body text (`< 18px`): $\ge 4.5 : 1$.
- Large headings (`>= 24px`) & active input borders: $\ge 3.0 : 1$.

## 6. Layout Proportions, Ergonomics & Icons
- **Split-Pane:** Golden Ratio (`38fr / 62fr`, ~`38% / 62%`) on desktop, collapsing to 1 column on mobile.
- **Aspect Ratios:** `1:1` for avatars/square tiles; `16:9` / `4:3` / `3:2` for media/cards.
- **Touch & Keyboard:** Minimum `44×44px` interactive targets, full `Tab`/`Enter`/arrow navigation with visible `:focus-visible` rings.
- **Feedback & Disclosure:** `< 100ms` immediate state feedback, `150ms–220ms` transitions, skeleton loaders, progressive disclosure for secondary details, concise 1-line "why" on recommendations.
- **No `lucide-react` icons:** Use clean typography and minimal text/Unicode indicators instead.
