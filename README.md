# minigraf-binding-template

Template repository for building a new [Minigraf](https://github.com/project-minigraf/minigraf) language binding.

## What's in this repo

| File | Purpose |
|---|---|
| `Cargo.toml` | Rust shim crate — depends on `minigraf` core, produces a cdylib |
| `src/lib.rs` | UniFFI scaffolding with comments at every extension point |
| `src/uniffi_bindgen.rs` | Entry point for the `uniffi-bindgen` CLI binary |
| `.github/workflows/ci.yml` | CI: `cargo test`, then package, consumer test and readme-sync |
| `.github/workflows/package.yml` | The only place artifacts are built (placeholder: the cdylib) |
| `.github/workflows/verify-published.yml` | Post-publish consumer test from the registry; opens a `release-broken` issue on failure |
| `consumer-test/run.sh` | Installs the artifacts into an empty project and runs the quick start and the contract |
| `consumer-test/readme_sync.py` | Checks that the README quick start is what the consumer test runs (canonical copy) |

## Creating a new binding

1. Click **Use this template** on GitHub to create your repo under `project-minigraf/<language>`.
2. Update `Cargo.toml`: rename the crate, pin `minigraf` exactly to the version you're targeting
   (`minigraf = "=2.x.y"`). Bindings map errors via `minigraf::MinigrafError::category()`;
   its message carries the stable error code (`[PRS-001] ...`).
3. Run `cargo test` to verify the Rust layer compiles and tests pass.
4. Add your language tooling (e.g. `java/`, `android/`, `Sources/`, etc.).
5. Generate language bindings with `uniffi-bindgen`:
   ```bash
   cargo build --release
   cargo run --bin uniffi-bindgen -- generate \
     --library target/release/libminigraf_ffi.<so|dylib|dll> \
     --language <kotlin|swift|python|...> \
     --out-dir <output-dir>/
   ```
6. Fill in the packaging and the consumer test (next section).
7. Add a `release.yml` following [Release workflow for a new binding](#release-workflow-for-a-new-binding).

## Packaging and the consumer test

Every binding proves, on every PR and in every release, that its package installs and
works the way a user installs it. Search for `TODO(binding)` to find every placeholder.

1. **`package.yml`** builds each artifact exactly as it is published, stamped with the
   `version` input (`0.0.0-ci` on PRs), checks its contents (native library, generated
   bindings, `LICENSE-MIT`, `LICENSE-APACHE`) and uploads it as `dist-<name>`. Nothing else
   builds release artifacts.
2. **`consumer-test/run.sh local <dist> <version>`** installs those artifacts into a fresh
   temporary project with the package manager, then runs `consumer-test/quickstart.<ext>`
   (the README quick start) and a contract test: in memory, file-backed with a reopen, the
   error type with its code, and the installed version. `registry <version>` does the same
   from the public registry, waiting up to 10 minutes for the version to appear. Resolve
   the dist path before `cd`, and pass relative paths to tools on Windows.
3. **`README.md`** gets a `## Quick start` section. readme-sync takes its first code block
   and requires every non-blank line, trimmed, to appear in the same order in
   `consumer-test/quickstart.<ext>`. The consumer may add imports, a wrapper and assertions
   around them. Set the file name in `ci.yml`. If the README covers more than one package,
   pass the section heading as a third argument.
4. **`ci.yml`**: one `consumer` leg per platform you publish for, downloading the matching
   `dist-<name>`.
5. **`release.yml`**: adapt the tested-identity, routing and recovery flow below;
   the template does not supply a release workflow.
6. **`verify-published.yml`**: implement the same consumer matrix in registry mode,
   with the tested source commit as `ref` and the ecosystem version as `version`.
   Keep `release-broken` reporting for production failures and exclude it from
   rehearsals. The template's registry placeholder intentionally fails.

The canonical `readme_sync.py` lives here; copy it unchanged.

## Release workflow for a new binding

This template has no `release.yml` and is not a cascade target. Its native package
and local consumer are placeholders; registry mode deliberately fails until a
binding implements it. Adapt the
[Python reference](https://github.com/project-minigraf/minigraf-python/tree/v3/.github)
and the matching publisher's adapter, including their fixture tests. The
[binding release spec](https://github.com/project-minigraf/minigraf/blob/v3/docs/superpowers/specs/2026-11-30-binding-release-routing-design.md)
defines the full contract; the following applies to the release workflow you add.

### Routing and workflow identity

Receive `repository_dispatch` type `core-release` with only
`client_payload.version`, the full tag (for example `v3.0.0-alpha`). Manual
recovery takes the same `version`. Validate before source selection or writes:
major 2 or 3, numeric minor/patch without leading zeroes, optionally `-alpha`,
`-alpha2` through `-alpha9`, `-beta`, `-beta2` through `-beta9`, or `-rc1` through
`-rc9`. Reject missing values, other majors, `rc10`, dotted prereleases and shell
metacharacters.

After the branch move (#937), route 3.x to `main` and 2.x to `v2.x`; build from
and fast-forward only that selected branch. A missing branch fails without a
fallback. Before the move, the old default-branch release workflow must reject
3.x with a message requiring #937. Java keeps its existing `v2.x`; its stale
`main` is replaced, not used as a source. Keep Swift's `swift-releases` history.

Production must run the current default branch's workflow definition; reject a
manual production dispatch with `--ref v2.x` or another non-default branch.
[Repository dispatch uses the default branch](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#repository_dispatch).
Keep workflow commit W (`github.workflow_sha`) separate from the immutable source
and prepared commits. Load release helpers from W. Relative reusable workflows
also come from the caller's commit, so W's CI, package and verification definitions
must support both source lines. Select source-specific tests from the checked-out
source, never from the artifact version: CI uses `0.0.0-ci` (Python
`0.0.0.dev0`). Missing required 3.x tests must fail. Keep push and PR triggers for
`main` and `v2.x` in both copies of CI; retaining `v3` during the move is harmless.
Serialize runs for the same tag without cancelling a running release.

### Exact dependency and build evidence

Convert the single `minigraf` dependency to crates.io `version = "=<semver>"`,
handling string, inline-table and dependency-subtable declarations. Remove
`git`, `rev`, `branch`, `tag` and `path`; preserve every other key, including
`features`, `default-features` and `optional`. Reject missing, duplicated or
malformed declarations. Wait within a bound for the exact unyanked registry
version, then resolve with `cargo update -p minigraf`; an API response alone does
not prove Cargo can resolve it. Do not add `--precise <semver>` while replacing
an old Git lock entry: Cargo can interpret that value as a Git revision.

Before building, check `Cargo.lock` and target-filtered `cargo metadata --locked`:
exactly one minigraf package, the exact version, crates.io source and checksum,
and agreement between lockfile and resolved graph. Features come from the graph,
not the lockfile: require the declaration's complete feature closure, including
`default` when enabled even if core declares `default = []`, and `browser` when requested.
Reject missing or unexplained features without changing default-feature settings.
Use locked build commands and reject indirect lockfile changes before accepting
artifacts. Fixture-test conversion and wrong-version/source/feature/lock failures
on both lines. A WASI build must also record the exact core tag commit (candidate
commit in rehearsal), not a moving core branch.

### Versions and channels

Keep `v` in the core/binding tag, such as `v3.0.0-alpha`. Swift uses
`source-v3.0.0-alpha` for its tested source and `v3.0.0-alpha` for its generated
package. Cargo, npm, Maven, SwiftPM version requirements and GitHub release names
use unprefixed SemVer, such as `3.0.0-alpha`. Python wheels, installed metadata
and registry installs use PEP 440: `alpha` → `a0`, `alphaN` → `aN`,
`beta` → `b0`, `betaN` → `bN`, `rcN` → `rcN`. Never use the Python spelling for
a Git tag or core dependency. Stamp the selected line's README; Swift uses
`exact: "3.0.0-alpha"` for a prerelease and restores `from:` for a stable release.
Maven consumers must check the resolved version, not just the requested coordinate.

Every npm publish specifies a dist-tag. Decide once for the entire package set:
prerelease → `next`; stable below the highest major on any package's `latest` →
`maintenance-v<major>`; otherwise → `latest`. Thus 2.x uses `latest` before
3.0.0 stable and `maintenance-v2` afterwards, including a partially completed
3.0.0 publication. This approved spelling supersedes the spec's `v<major>`:
[npm rejects tags that parse as version ranges](https://docs.npmjs.com/cli/v11/commands/npm-dist-tag/#caveats).
When adapting an older helper that returns `v2`, update its channel decision and
fixtures to use `maintenance-v2` before enabling publication. Serialize
channel reconciliation across all versions, re-read channels inside that lock,
never move one backwards, and report disagreements between packages. For GitHub
releases, mark prereleases as such and never mark a lower-major stable release
Latest. Repair existing classification/channels even when no upload is needed.

### Tested identity and recovery

Build artifacts only in `package.yml`, then run all source tests, README sync and
local consumers before exposing a tag or package. Seal the tested identity:
full tag, W, source/prepared SHAs, source/write branch, resolved dependency and
features, artifact names/digests and successful consumer legs. The reference
uploads an immutable Actions evidence artifact before tagging; the annotated tag
points to its artifact ID and archive digest. Recovery authenticates the original
repository, workflow, run/attempt and successful sealing job, then verifies the
archive and every original file. It requests **90-day retention**, subject to
repository policy. Expired/deleted evidence and legacy tags without that evidence
fail closed; document the retention and keep the original run/artifacts available.

If the tag exists, resume its tested prepared commit even if the branch advanced.
Require containment in the selected branch and the exact dependency/provenance;
never delete or move a public tag. If neither a tag nor a publication exists,
prepare and test again from the source head; published files without tested evidence
are a recovery conflict. Compare every published item to the original tested digest; upload
only missing original files, or a rebuild whose digest is identical (Maven).
A conflicting digest, unknown public file, unavailable original or registry read
error is a recovery conflict, not permission to overwrite or assume absence.
Recognize pending/published Central deployments without resubmission; an
unidentified deployment must resolve within a bound or fail closed. Investigate a
failed unpublished deployment before any operator cleanup. Swift retains both
its source tag and generated SemVer tag; the latter identifies the generated
`swift-releases` tree and checksum, which must match the original zip even when
that asset was never uploaded. Serialize updates to that shared branch across
both lines and never treat a failed fetch as an absent branch.

A finished release re-dispatched by the cascade is a resume: compare its existing
files, upload nothing, reconcile channels/metadata, and run the exact-version
registry consumer again using the tested source commit. Success requires that
verification; retain production `release-broken` reporting. To retry one binding,
run `gh workflow run release.yml --ref main -f version=v3.0.0-alpha` in its repo
after the move. For verification alone, pass both workflow and consumer refs:
`gh workflow run verify-published.yml --ref main -f version=<ecosystem-version> -f ref=<prepared-source-sha>`.
The workflow ref chooses W; the input ref chooses the consumer contract.

### Rehearsal and handoff

Implement explicit manual `rehearsal=true`; repository dispatch cannot enable it.
Use the same W, preparation, package and local consumer path as production,
always preparing from the source head and reporting the production resume decision.
Before #937, label rehearsal-only aliases: 3.x `main → v3`, 2.x `v2.x → main`
(Java uses its real `v2.x`). Require a full candidate core SHA for 3.x, retain its
features, and record its actual crate version separately from the alpha artifact
label. For 2.x, convert to the real registry crate `2.0.12` and check provenance.
The Python reference transports prepared commits in Git bundles in both modes;
it pushes no temporary refs, so the pushed/deleted-ref lists are empty.

Rehearsal must exclude tag/branch writes, registry uploads, channel changes,
GitHub releases/assets, issue/label/comment writes and workflow dispatches at the
job and helper boundaries. Run-scoped Actions artifacts and summaries hold the
evidence. Skip registry verification and its issue reporter in rehearsal; use
local consumers. Record W, physical branch and alias, source/prepared SHA, write
target, both version spellings, dependency/checksum or candidate SHA, resolved
features, WASI SHA where applicable, artifact digests, consumer legs/results and
unchanged public state. Hosted runs must prove the write jobs were skipped;
fixtures alone are not the 14-path rehearsal ledger.

Coordinate the final common core pin and green exact-tip CI before #937, which
owns the real-branch routing check after renaming. #929 owns publication and its
registry/channel checks, including this template's exact published-alpha registry
pin. Template #6 stays open for that pin and its remaining API review; this
guidance does not claim the alpha has been published.

## Why not depend on `minigraf-ffi`?

UniFFI's `setup_scaffolding!()` macro generates `extern "C"` symbols in the **final** cdylib
crate. Re-exporting from a crate that already called it causes duplicate symbol errors at
link time. Always embed the scaffolding in your own crate and depend on `minigraf` core
directly. See the existing binding repos (`minigraf-python`, `minigraf-java`, etc.) for
complete examples.

## License

MIT OR Apache-2.0
