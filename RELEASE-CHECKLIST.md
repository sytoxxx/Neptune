# Release checklist

## Source release candidate

- [ ] Verify the repository's private visibility and current remote commit.
- [ ] From a clean checkout of the candidate, run all three commands in [Build and test](README.md#build-and-test).
- [ ] Check the shared schemes, phone and Watch bundle relationships, deployment targets, app icons and privacy manifests in the build products.
- [ ] Confirm the source tree contains no credentials, personal signing data, personal documents or build output.
- [ ] Record toolchain, test results, simulator sizes and the workflows actually run in [TESTING.md](TESTING.md).
- [ ] Verify the [English](INSTALLATION.md) and [German](INSTALLATION-DE.md) installation guides, documentation links and release notes.
- [ ] Push the verified commit, create a versioned tag and publish a GitHub pre-release in the private repository. GitHub provides source archives for the tag. Confirm release metadata with an authorized account.

## Paired physical devices

Follow the [hardware checklist](TESTING.md#physical-device-acceptance-checklist-not-yet-executed). Record both device models, OS versions, date and result. Before wider distribution, verify installation and provisioning renewal, document import, ack and retry through disconnect/reconnect, offline reading, motion and lifecycle privacy, biometrics, accessibility, and memory and energy in Instruments. Keep signed device builds in the intended Apple distribution channel.
