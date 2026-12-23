# qamra-spike

A temporary technical experiment, **not a product and not a release**. It checks whether two open source Windows programs can work together with one theme and a right-to-left Arabic interface.

- [rustyfiles](https://github.com/gelenmedya/rustyfiles) at `9c607393`, MIT, with `patches/rustyfiles.patch`: a "Task manager" entry in the sidebar.
- [Argus](https://github.com/Ray-lea/Argus) at `ebb76e87`, AGPL-3.0-or-later, with `patches/argus.patch` (changed 2026-12-23): theme colours, a solid window background and embedded fonts.

This repository is not affiliated with or endorsed by either project. Their names and logos belong to their owners. Please do not report problems with these test builds to them.

The build files are unsigned, so Windows or an antivirus may warn about them. Do not turn off your antivirus for them.

## Build

`.github/workflows/build.yml` checks out both projects at the commits above, applies the patches and builds. The complete source of a test build is those commits plus this repository.

To build by hand, check out a project at its commit, run `git apply` with its patch, then follow the project's own build instructions.

## Licences

Patches to Argus and this repository's own files: AGPL-3.0-or-later (`LICENSE`). The rustyfiles patch: MIT (`licenses/rustyfiles-MIT.txt`). Readex Pro and Alexandria: SIL Open Font License (`theme/fonts/*-OFL.txt`).
