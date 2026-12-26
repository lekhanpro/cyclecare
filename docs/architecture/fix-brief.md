# Fixing the 3.1 review findings

`review-3.1.json` holds 27 findings, numbered from 0 in the order of the list. Each was traced through the code by a reviewer,
who can still be wrong: reproduce it first (a failing test), then fix the cause, then see the test pass. If a finding is not
real, say why in your report. Read `builder-brief.md` first; its rules hold.

- Fix at the root, once, where every screen gets it. No copy of a rule in a widget.
- Never weaken a safety, privacy or data test. Each fix gets a test that failed before it.
- Three people work at the same time on different findings. Stay inside yours, touch other files as little as possible.
