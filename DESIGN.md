# CycleCare UI/UX direction

The approved redesign lives in [`redesign/`](redesign/). Migrate the Flutter application to this UI/UX with **all existing elements and the complete redesigned screen inventory**. This includes the Home phase bar and phase/window details, grouped logging, all secondary pages, reminders, and fluid motion.

Home now also requires the interactive cycle circle and linked educational hormone-pattern graph in `redesign/home-precision.js`. Preserve the existing phase bar and every phase/window section alongside them. The graph must remain explicitly illustrative; never imply the app has measured a user's hormones. Keep the pet outside the cycle circle in its separate companion section. Provide visible pet play/pause controls, honor reduced motion by default, and allow an explicit motion preference. Support direct graph scrubbing, hormone focus, phase zoom and chart expansion.


The companion motion reference is now [`redesign/PET_ANIMATION.md`](redesign/PET_ANIMATION.md): articulated SVG pets with independent joints, face movement, held props and useful care actions. Use the delivered rigs and the same state contract for future additions. Whole-PNG bobbing is superseded. Preserve the separate companion section, visible motion controls, reduced-motion defaults and honest links to logging/reminders. The supplementary Rive files are actual verified animation assets, with a smaller state catalogue than the browser.


**Pet appearance:** preserve the approved original soft 3D clay PNG look. The flat SVG redraw is superseded. Current texture-preserving browser rigs live in `redesign/assets/pets/textured-rigs/`; original-bitmap Rive assets live in `redesign/rive-companions/textured-exports/`. Keep the useful spring-driven actions while retaining the original character faces/material. Do not reintroduce the rejected vector appearance in new features.

Every future feature, screen, dialog, dropdown, state and project addition must retain the same typography, colours, spacing, components, icon family and motion language. Extend this design system instead of creating a new visual style for each addition.

Before implementing UI, read:

1. [`redesign/IMPLEMENTATION_PLAN.md`](redesign/IMPLEMENTATION_PLAN.md) — mandatory visual, motion, accessibility and implementation-order requirements.
2. [`redesign/SCREEN_INVENTORY.md`](redesign/SCREEN_INVENTORY.md) — existing routes, nested pages and required states.
3. [`redesign/logging-catalog.json`](redesign/logging-catalog.json) — all logging fields/options and their implementation status.
4. [`redesign/REDESIGN.md`](redesign/REDESIGN.md) — preview, screenshots, assets and research evidence.

**Implement missing features first at the domain, local storage, validation and migration layers. Then connect them to this same UI/UX.** A planned control in the preview does not mean the Flutter feature is implemented. Preserve existing data and behaviour, make absence/none/unknown distinct, and never silently drop old records during migration.

Keep tracking offline-first, sign-in optional, sharing explicit, estimates honest and private data private. Support reduced motion, text scaling and accessible targets throughout. The current browser prototype and screenshot exports are design artifacts; they are not a completed Flutter migration.
