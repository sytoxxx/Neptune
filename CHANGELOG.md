# Changelog

## 1.0.0-rc.1

- Added beginner installation guides in English and German covering private GitHub access, simulator and device builds, signing, updates and renewal.
- Added a troubleshooting guide and release acceptance checklist.
- Fixed Photos picker presentation from the Library menu. Imports keep the original encoding and orientation without a full-resolution re-encode on the UI thread.
- Added format validation for image imports and limited iPhone image preview decode size.
- Made import publication transactional and advanced recovery metadata before deleting originals or Watch tiles.
- Cleaned up interrupted staging work at launch and preserved active progress while operations overlap.
- Improved Watch reading controls, adjustment dismissal, drag cancellation and VoiceOver zoom actions.
- See [TESTING.md](TESTING.md) and the GitHub release notes for the verification scope.

## Stabilization baseline

- Added atomic metadata backup and recovery with preservation of unreadable files.
- Added a bounded, resolution-aware Watch tile cache and debounced reading-position persistence.
- Bounded file-transfer attempts across launches and tied Watch acknowledgement to durable installation.
- Covered rotated and cropped pages, multi-page PDF rendering, archive corruption and transfer ordering.
- Improved app-switcher coverage and the empty library on small Watch displays.
