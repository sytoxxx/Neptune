# Neptune — Product Specification

> **Reconstructed document.** The owner's full original specification was announced but never
> delivered as a separate message during phase 1 (2026-12-03). This file was rebuilt from the owner's
> phase-1 instructions and the imported project's README (`docs/history/IMPORTED-README.md`). If the
> original turns up, it wins; reconcile and update this file.

## Product

- **Name:** Neptune. **Tagline:** "Your information. Within reach."
- **Platforms:** native iPhone app plus a companion Apple Watch app (single-target watchOS app embedded
  in the iPhone app).
- **Purpose:** keep the documents you need — boarding passes, tickets, notes, manuals — readable on
  the wrist, offline and privately.
- **No** accounts, servers, analytics, ads or third-party packages. Internet is never needed for viewing.

## Functional requirements

### iPhone
1. Import PDF, PNG, JPG/JPEG from Files (including iCloud/Files providers) and images from Photos (system
   PhotosPicker, no photo-library permission). Photos supports JPEG, PNG, HEIC and HEIF.
2. Validate imports: size ≤ 150 MiB, 1–200 pages, reject password-protected or corrupt PDFs.
3. Library: grid with thumbnails, search, sort (name/date), folders (one level), rename, move,
   manual reorder, delete with confirmation.
4. Document preview (PDFKit for PDFs, zoomable image view for images).
5. Send to Apple Watch: render pages to watch-sized tiles, package them, transfer with
   WatchConnectivity, and show honest status (queued, transferring, awaiting confirmation, retrying,
   rejected, on Watch).
6. Watch management: connection status (paired / app installed / ready), transfers in flight with
   cancel, inventory of what is on the Watch with remove.
7. Settings: Watch privacy settings (synced to Watch), optional App Lock (Face ID/Touch ID/passcode),
   storage summary, re-show onboarding.
8. Privacy shield in the app switcher.

### Apple Watch
1. Offline library of received documents, with reading-progress per document.
2. Tiled viewer: Digital Crown zoom 1–8×, drag to pan, double-tap 3× zoom, single tap toggles controls,
   page navigation, brightness/contrast (software image effect), reading position restored.
3. Privacy: hide on shake, turn-away rotation, wrist-down/Always-On dimming, inactivity timeout, app
   inactive; optional haptic. Never draw the document while hidden, dimmed or inactive. Resume needs
   an explicit tap. In-app clock while hidden.
4. Remove documents (swipe).

### Transfer reliability
- A transfer counts as delivered only after the Watch acknowledges the stored revision.
- Integrity: per-record CRC32, exact lengths, no trailing data, JPEG marker checks, no archive-controlled
  paths, staged unpack then atomic swap.
- Revisions and tombstones prevent stale or out-of-order transfers from resurrecting deleted documents.
- Retries survive relaunch; watchOS decides actual delivery timing (documented to the user).

## Non-functional requirements
- iOS 17 / watchOS 10 minimum. Newer APIs (Liquid Glass, iOS/watchOS 26) behind `#available`.
- Premium design: OLED black, deep navy, ocean blue, subtle violet; centralized tokens; restrained
  native motion; Reduce Motion respected; VoiceOver labels; Dynamic Type.
- Memory-bounded rendering on iPhone (≤ 1800×2400 per page) and viewing on Watch (only visible tiles).
- Files under Application Support, excluded from backup, `completeUntilFirstUserAuthentication`.
- Clone-and-run: no absolute paths, no personal account, no paid membership for simulator builds.
- Never claim functionality that is not implemented or not verified.

## Out of scope (current)
- Cloud sync, sharing, editing/annotation, OCR, nested folders, Watch-originated imports,
  complications/widgets, App Store metadata.
