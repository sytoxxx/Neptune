# Handoff — December 3, 2026

Neptune is a native iPhone and Apple Watch app in the private [GitHub repository](https://github.com/sytoxxx/Neptune).
Phase 2 started at `3a7966d170f04cbedca3d13df96632be7a549fe2`. Both simulator targets built from a
fresh clone of that baseline, and its 24 unit tests passed.

Phase 2 added recovery from an atomic metadata backup, a bounded Watch tile cache, debounced reading
position saves, a persistent transfer retry budget, and durable Watch installation and removal before
acknowledgement. Renderer tests use the same Core Graphics and ImageIO implementation as the iPhone app.
App Lock removes library UI from the view hierarchy while locked and uses a scene-local privacy shield
when inactive. The transfer message format and deployment targets remain compatible with phase 1.

See [TESTING.md](TESTING.md) for the latest verification and the hardware checklist,
[INSTALLATION.md](INSTALLATION.md) and [INSTALLATION-DE.md](INSTALLATION-DE.md) for installation, and [TASKS.md](TASKS.md) for remaining work.
Physical iPhone and Apple Watch verification remains pending. The separate original product
specification was unavailable, so phase 2 used [SPECIFICATION.md](SPECIFICATION.md).
