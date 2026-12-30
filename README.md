# minigraf-binding-template

Template repository for building a new [Minigraf](https://github.com/project-minigraf/minigraf) language binding.

## What's in this repo

| File | Purpose |
|---|---|
| `Cargo.toml` | Rust shim crate — depends on `minigraf` core, produces a cdylib |
| `src/lib.rs` | The UniFFI shim shared by the Python, Java, Android and Swift bindings: open options, query cursors, prepared queries, the fact log and the log writer |
| `uniffi.toml` | Kotlin renames for the shim's `close()` methods |
| `src/uniffi_bindgen.rs` | Entry point for the `uniffi-bindgen` CLI binary |
| `.github/workflows/ci.yml` | CI: fmt, clippy, tests, package, consumer test and readme-sync |
| `.github/workflows/package.yml` | The only place artifacts are built (placeholder: the cdylib) |
| `.github/workflows/verify-published.yml` | Post-publish consumer test from the registry; opens a `release-broken` issue on failure |
| `consumer-test/run.sh` | Installs the artifacts into an empty project and runs the quick start and the contract |
| `consumer-test/readme_sync.py` | Checks that the README quick start is what the consumer test runs (canonical copy) |

## Creating a new binding

1. Click **Use this template** on GitHub to create your repo under `project-minigraf/<language>`.
2. Update `Cargo.toml`: rename the crate and pin an immutable core revision.
   The 3.x `main` line currently pins `bf6c7deb10cc40b50a8613ecd59f8b3ec683c6f5`.
   When changing the target core version, run `cargo update -p minigraf` and commit
   `Cargo.lock`; verify that its Git source and revision agree before building.
   At release, convert to an exact registry dependency and verify its checksum.
   The 2.x template remains on `v2.x`.
3. Run `cargo fmt --check`, `cargo clippy --locked --all-targets -- -D warnings`
   and `cargo test --locked` to verify the Rust layer.
4. Add your language tooling (e.g. `java/`, `android/`, `Sources/`, etc.).
5. Generate language bindings with `uniffi-bindgen`:
   ```bash
   cargo build --locked --release
   cargo run --locked --bin uniffi-bindgen -- generate \
     --library target/release/libminigraf_ffi.<so|dylib|dll> \
     --language <kotlin|swift|python|...> \
     --out-dir <output-dir>/
   ```
6. Fill in the packaging and the consumer test (next section).
7. Add a `release.yml` following [Release workflow for a new binding](#release-workflow-for-a-new-binding).

## Core 3.x compatibility

The template pins core `bf6c7deb10cc40b50a8613ecd59f8b3ec683c6f5`, which adds
public bounded updates and read and commit versions after `3.0.0-alpha`. Default features remain enabled.
The core requires Rust **1.89**; CI uses stable Rust.
The [release changelog](https://github.com/project-minigraf/minigraf/blob/v3.0.0-alpha/CHANGELOG.md)
and the published crate's public re-exports were reviewed for this update:

- `Minigraf::open`, `in_memory`, `execute` and `checkpoint` retain the signatures
  used here. Tests cover memory databases, checkpointing and file reopen.
- `MinigrafError` still supplies `category()`, `code()` and `[XXX-NNN] message`
  display. `ErrorCategory` remains non-exhaustive with Parser, Query, Storage,
  Wal, Api and Internal; all six are tested through the shim's error conversion.
- `Value` is non-exhaustive: all eight published variants, including `Set`, are
  handled explicitly in typed and JSON conversions, with a debug-string fallback
  for future variants. `QueryResult` still has four variants (`Transacted`,
  `Retracted`, `Ok`, `QueryResults`), handled by an exhaustive match and tests.
- The shared UniFFI surface already matches the Python binding: cursors, fact
  logs and writers, prepared queries and limits, user functions, owned write
  transactions and options, sets, override policy and typed incoming references.
  No additional shim methods are needed for this release. Core `verify()` and
  `rebuild_indexes()` remain Rust-only APIs in the release's binding contract.

Format v8 migration is one-way: retain a backup of v2 `.graph` and `.wal` files
before a read-write open. See the changelog for query semantic changes, including
strict UTC timestamps, valid-time windows and aggregate behavior; Datalog is
passed to core unchanged. Keep the language wrappers and tests aligned with
these semantics when creating a binding.

## Packaging and the consumer test

On every PR and release, install the packaged binding in a fresh project and run
the quick start and installation tests. Search for `TODO(binding)` to find every placeholder.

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
4. **`ci.yml`**: one `consumer` job per supported platform, downloading the matching
   `dist-<name>`.
5. **`release.yml`**: follow the instructions below to select the source branch, record what
   was tested and handle retries. The template does not supply a release workflow.
6. **`verify-published.yml`**: run the same consumer jobs in registry mode. Pass the
   tested source commit as `ref` and the registry's version string as `version`.
   Keep `release-broken` reporting for production failures and exclude it from
   rehearsals. The template's registry placeholder intentionally fails.

The canonical `readme_sync.py` lives here; copy it unchanged.

## Release workflow for a new binding

This template has no `release.yml` and is not a cascade target. Its native package
and local consumer are placeholders; registry mode deliberately fails until a
binding implements it. Adapt the
[Python reference](https://github.com/project-minigraf/minigraf-python/tree/main/.github)
and the matching publisher's adapter, including their fixture tests. The
[binding release spec](https://github.com/project-minigraf/minigraf/blob/main/docs/superpowers/specs/2026-11-30-binding-release-routing-design.md)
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
Record workflow commit W (`github.workflow_sha`) separately from the fixed source
and prepared commits. Load release helpers from W. GitHub also resolves relative
reusable workflows at W, so its CI, package and verification workflows must support
both release lines. Choose
tests from the checked-out source, not the artifact version: CI uses `0.0.0-ci` (Python
`0.0.0.dev0`). Missing required 3.x tests must fail. Keep push and PR triggers for
`main` and `v2.x` in both copies of CI; retaining `v3` during the move is harmless.
Serialize runs for the same tag without cancelling a running release.

### Exact dependency and build evidence

Convert the single `minigraf` dependency to crates.io `version = "=<semver>"`,
handling string, inline-table and dependency-subtable declarations. Remove
`git`, `rev`, `branch`, `tag` and `path`; preserve every other key, including
`features`, `default-features` and `optional`. Reject missing, duplicated or
malformed declarations. Stop if the exact, unyanked registry version does not appear within the retry
limit. Then resolve it with `cargo update -p minigraf`; an API response alone does
not prove Cargo can resolve it. Do not add `--precise <semver>` while replacing
an old Git lock entry: Cargo can interpret that value as a Git revision.

Before building, check `Cargo.lock` and target-filtered `cargo metadata --locked`:
exactly one minigraf package, the exact version, crates.io source and checksum,
and matching versions and sources in the lockfile and Cargo metadata. Check enabled
features in Cargo metadata, not the lockfile, including features enabled transitively,
`default` when enabled even if core declares `default = []`, and `browser` when requested.
Reject missing or unexplained features without changing default-feature settings.
Use locked build commands and reject indirect lockfile changes before accepting
artifacts. Use fixtures on both lines to test conversion and rejection of wrong versions,
sources, features or lockfiles. A WASI build must also record the exact core tag commit (candidate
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
fixtures to use `maintenance-v2` before enabling publication. Allow only one job at a time to reconcile release channels across all versions.
Read the channels again after taking the lock, never move one backwards, and report
differences between packages. For GitHub
releases, mark prereleases as such and never mark a lower-major stable release
Latest. On retry, fix the GitHub release classification and release channels even if no
files need uploading.

### What to save before tagging and how to retry

Build artifacts only in `package.yml`, then run all source tests, README sync and
local consumer tests before exposing a tag or package. Record the full tag, W,
source and prepared commits, source and write branches, resolved dependency and
features, artifact names and hashes, and consumer jobs that passed. Seal that
record before tagging so recovery can verify the original evidence. The reference
uploads an immutable Actions evidence artifact before tagging; the annotated tag
points to its artifact ID and archive digest. Recovery authenticates the original
repository, workflow, run/attempt and successful sealing job, then verifies the
archive and every original file. It requests **90-day retention**, subject to
repository policy. Stop if evidence expired, was deleted or was never recorded for a legacy tag.
Document the retention period and keep the original run and artifacts available.

If the tag exists, resume its tested prepared commit even if the branch advanced.
Verify that the prepared commit is still in the selected branch's history and
that its dependency and provenance match the saved evidence. Never delete or move
a public tag. If neither a tag nor a publication exists,
prepare and test again from the source head; published files without tested evidence
are a recovery conflict. Compare every published item to the original tested digest; upload
only missing original files, or a rebuild whose digest is identical (Maven).
A conflicting digest, unknown public file, unavailable original or registry read
error is a recovery conflict, not permission to overwrite or assume absence.
Recognize pending/published Central deployments without resubmission; stop
if you cannot identify a deployment within the retry limit. Investigate a
failed unpublished deployment before any operator cleanup. Swift retains both
its source tag and generated SemVer tag. The generated tag identifies the
`swift-releases` tree and checksum, which must match the original zip even when
that asset was never uploaded. Serialize updates to that shared branch across
both lines and never treat a failed fetch as an absent branch.

If the cascade dispatches an already completed release, compare the existing files,
upload nothing, correct channels and metadata, and install and test the exact version
from the registry again using the tested source commit. Success requires that
verification; retain production `release-broken` reporting. To retry one binding,
run `gh workflow run release.yml --ref main -f version=v3.0.0-alpha` in its repo
after the move. For verification alone, pass both workflow and consumer refs:
`gh workflow run verify-published.yml --ref main -f version=<ecosystem-version> -f ref=<prepared-source-sha>`.
The workflow ref chooses W; the input ref chooses the consumer contract.

### Rehearsal and handoff

Implement explicit manual `rehearsal=true`; repository dispatch cannot enable it.
Use the same workflow commit, preparation, packaging and local installation tests
as production. Prepare from the source head and report whether production would resume.
Before #937, label rehearsal-only aliases: 3.x `main → v3`, 2.x `v2.x → main`
(Java uses its real `v2.x`). Require a full candidate core SHA for 3.x, retain its
features, and record its actual crate version separately from the alpha artifact
label. For 2.x, convert to the real registry crate `2.0.12` and check provenance.
The Python reference transports prepared commits in Git bundles in both modes;
it pushes no temporary refs, so the pushed/deleted-ref lists are empty.

Rehearsal must exclude tag/branch writes, registry uploads, channel changes,
GitHub releases/assets, issue/label/comment writes and workflow dispatches. Enforce this both in workflow jobs and in their helpers.
Save the evidence in Actions artifacts and summaries for the run. Skip registry verification and its issue reporter in rehearsal; use
local consumers. Record W, physical branch and alias, source/prepared SHA, write
target, both version spellings, dependency/checksum or candidate SHA, resolved
features, WASI SHA where applicable, artifact digests, consumer jobs and their results,
and evidence that public state did not change. Record hosted runs for every binding
on both release lines in the rehearsal ledger and verify that write jobs were
skipped. Local fixtures do not replace these runs.

Before the routing check, pin every binding to the same final core commit and
confirm CI passes on the exact tip commit of each binding branch on both release
lines. [Core #937](https://github.com/project-minigraf/minigraf/issues/937) owns
the routing check on the renamed branches.
[Core #929](https://github.com/project-minigraf/minigraf/issues/929) tracks alpha
publication and its registry and release-channel checks. Core `3.0.0-alpha` was
published on 2026-12-08; the API review above includes the subsequent
transaction update surface. The template remains outside the seven-binding cascade.

## APIs every binding exposes

Every binding exposes the same objects, specified in minigraf's
[`docs/superpowers/specs/2026-10-07-binding-etl-surface-design.md`](https://github.com/project-minigraf/minigraf/blob/main/docs/superpowers/specs/2026-10-07-binding-etl-surface-design.md):

- `MiniGrafDb.open_with_options(path, OpenOptions)`, `query()` → `MiniGrafCursor`,
  `fact_log(FactFilter)` → `MiniGrafFactLog`, `current_tx_count()`;
- `MiniGrafLogWriter` (`create`, `append`, `append_batch`, `advance_tx_count`,
  `tx_count`, `finish`, `close`, `is_open`);
- `MiniGrafDb.prepare(text)` → `MiniGrafPreparedQuery`, with `execute(bindings)` (JSON)
  and `query(bindings)` (`MiniGrafCursor`); bindings are a map from slot name (no `$`)
  to `MiniGrafBindValue` (`Value`, `Entity`, `TxCount`, `Timestamp`, `AnyValidTime`).
  A prepared query keeps its database open until both are freed. Specified in
  [`docs/superpowers/specs/2026-10-24-prepared-query-ffi-design.md`](https://github.com/project-minigraf/minigraf/blob/main/docs/superpowers/specs/2026-10-24-prepared-query-ffi-design.md);
  each binding also accepts the plain value types customary in that language (§4.2);
- `FactRecord` with a lossless `MiniGrafValue`; counts are signed 64-bit integers
  because Kotlin's unsigned types cannot be called from Java;
- `MiniGrafValue::Set { value }`: a set value's elements in canonical order, in query
  results' typed forms, fact records and bind values; an element that is a set is
  `API-021`. `execute()` JSON returns a set as an array. Each language accepts its
  native set type as a plain bind value (minigraf#316);
- `MiniGrafError` variants by core error category: `Storage`, `Query`, `Parse`,
  `Api` (bad arguments, closed objects, invalid query bindings) and `Other` (internal).
- `OpenOptions.allow_overrides: Option<Vec<Overridable>>` (`MaxDerivedFacts`, `MaxResults`,
  `QueryMemoryLimit`, `MaxIterations`): settings that query text may override. If omitted,
  use `overridable_defaults()`, which reads `Overridable::DEFAULTS` from the core
  (currently `MaxDerivedFacts`, `MaxResults`, `MaxIterations`). A supplied list replaces
  the defaults. An empty list rejects all query overrides (`API-025`). Read the exported
  language constant from `overridable_defaults()` instead of duplicating the list
  (minigraf#872);
- `OpenOptions.transaction_chunk_facts` and `OpenOptions.max_iterations` (rounds per stratum
  of a rule query, else `INT-020`; `i64::MAX` is no limit); a negative count is `API-017`;
- `MiniGrafPreparedQuery.with_max_derived_facts(n)`, `with_query_memory_limit(bytes)` and
  `with_max_iterations(n)`: each returns a new prepared query with that limit and leaves the
  receiver unchanged; `i64::MAX` is no limit, negative values return `API-017`. `allow_overrides` does not restrict these methods. A derived query keeps its database open, as any prepared query does:

  ```python
  reach = db.prepare("(query [:find ?x ?y :where (reach ?x ?y)])")
  small = reach.with_max_derived_facts(10_000)  # reach is unchanged
  ```
- `MiniGrafDb.register_predicate(name, MiniGrafPredicate)` and
  `register_aggregate(name, MiniGrafAggregate)`: user functions written in the language
  (minigraf#180), described in the next section.

Add iterators for cursors and fact logs and a scoped writer that finishes on success
and closes on failure. Test them in the target language; see
`minigraf-python/tests/test_etl.py` for an example.

## User functions

Specified in minigraf's
[`docs/superpowers/specs/2026-10-24-udf-uniffi-design.md`](https://github.com/project-minigraf/minigraf/blob/main/docs/superpowers/specs/2026-10-24-udf-uniffi-design.md)
§6. Copy this section into the binding's README with the language's own example.

- A predicate implements `MiniGrafPredicate.test(value) -> bool` and is called in Datalog
  as `[(name ?v)]`. An aggregate implements `MiniGrafAggregate.accumulator()`, which
  returns a new `MiniGrafAccumulator` (`step(value)`, `finish(count)`) for each group or
  window partition, and is used as `(name ?v)` in `:find` or with `:over`.
- **Failures.** A callback that throws stops the query with `QRY-014`, raised as
  `MiniGrafError.Query`. The callback does not return `false` or a missing value. Throw
  `MiniGrafUdfError.Failed(msg)` to choose the message. Any other exception also fails the
  call, with its first line (class and message) as the message. A `Ref` returned by `finish` must contain a UUID; otherwise the call fails.
- **Lifecycle.** The database keeps a strong reference to each registered object until
  the database and every cursor and prepared query opened from it are dropped. There is
  no unregister. Predicates and aggregates have separate names, and registering a name
  twice in either is an error (`INT-040`). A query sees the functions
  registered when it opened.
- **Threading.** A callback runs on the thread that calls `execute` (of the database or
  a prepared query) or a cursor's `next_batch`, including a prepared query's cursor. Queries on different threads may call the same object at
  once, so it must be thread-safe. One accumulator is used by one query on one thread at
  a time.
- **Cost.** Each call crosses the FFI once: one foreign call per value.
- **Re-entry.** A callback may query the same database, open a cursor or register another
  function. Inside a write transaction, prohibited calls still return `INT-001`. Each
  `MiniGrafDb` method releases the handle lock after cloning the database, before
  it calls the core.

What each generator produces (UniFFI 0.31.1; the traits need `#[uniffi::export(with_foreign)]`,
without which they are not implementable outside Rust):

| Language | Implement | Throwing |
|---|---|---|
| Python | subclass `MiniGrafPredicate` / `MiniGrafAggregate` / `MiniGrafAccumulator` | raise `MiniGrafUdfError.Failed(msg)`, or any exception. UniFFI's ctypes calls release the GIL; the callback re-acquires it |
| Kotlin | `interface MiniGrafPredicate` etc. (`MiniGrafPredicateImpl` is the Rust-side class) | the interfaces carry no `@Throws`: Kotlin throws `MiniGrafUdfException.Failed(msg)`; Java, which cannot throw that checked exception from them, throws an unchecked exception instead |
| Swift | `protocol MiniGrafPredicate: AnyObject, Sendable` etc. | the methods are `throws`: throw `MiniGrafUdfError.Failed(msg:)`. An implementation is a class that is `Sendable` (immutable `final`, or `@unchecked Sendable` with its own locking) |

## Write transactions

`MiniGrafDb.begin_write()` / `begin_write_with(TxOptions { synchronous, chunk_facts })`
return a `MiniGrafWriteTransaction` with `execute`, `execute_with`, `incoming_refs`, `commit`,
`commit_with_version`, `rollback` and `is_open`, built on core's `OwnedWriteTransaction` (minigraf#824).
Its behaviour, which every binding documents:

- `execute` returns what `MiniGrafDb.execute` returns; a staged write returns
  `{"ok":true}`, a query reads the staged state, a failed statement stages nothing and
  leaves the transaction open. No cursors or prepared queries inside a transaction.
- `commit` applies everything as one transaction. An error does not mean that the changes
  were rolled back: checkpointing and WAL cleanup can fail after the changes are applied.
  `rollback` discards them. A finished transaction's `execute`, `execute_with`,
  `incoming_refs`, `commit` and `commit_with_version` are API-018; `rollback` does nothing. Freed while open, it rolls back. Commit is always explicit:
  a language's scope form (Python `with`, Kotlin `use`, a Swift closure) rolls back on
  exit unless committed.
- An open transaction holds the write lock. On the thread that opened it, database
  calls fail with `INT-001`, including calls from that transaction's callbacks.
  A callback also cannot call `execute`, `incoming_refs`, `commit`,
  `commit_with_version` or `rollback` on
  its own transaction. Writes and new write transactions on other threads wait;
  queries on those threads read committed data. The transaction keeps its database
  open. Rules registered in the transaction survive a rollback.
- Kotlin: the generated `close()` frees the object (and so rolls back unless
  committed); add `beginWrite(options)` over `beginWriteWith`.

### Read and commit versions

`MiniGrafCursor.snapshot_version()` returns the newest transaction number recorded in the
history the cursor reads (0 for an empty history), and
`MiniGrafWriteTransaction.commit_with_version()` returns the number of the commit, or
`None` when there was nothing to record (minigraf#1031). On one open database, until
its counter runs out, the read includes the commit exactly when the first is at least the
second.

- They are `u64` and `Option<u64>`, never a saturated or signed count: a rounded number
  would compare wrongly. Keep the empty commit distinct from every number.
  Java cannot call the Kotlin `ULong` methods, so give it static `BigInteger` facades.
- The cursor keeps its number after the last row. The shim's `close()` makes it API-018
  (in Kotlin that is `release()`; the generated `close()` destroys the object), so read
  the number before leaving a scope form that closes the cursor.
- A failed lookup can be retried while rows remain. The lookup made at the end of the rows
  never fails `next_batch`; if it fails, `snapshot_version` returns that error from then on.
- `next_batch` and `snapshot_version` fail with "the cursor is already reading a batch" in
  a callback that the cursor's own batch is running. Other threads wait for the batch.
- An error gives no number, even if reads already show the facts.
- Link to core's [comparison limits](https://github.com/project-minigraf/minigraf/blob/main/docs/DURABILITY.md#read-and-commit-versions)
  from each binding's README.

### Incoming references (v3)

The Rust method is
`tx.incoming_refs(target: String, max_links: i64, max_records: i64) -> Result<IncomingRefs, MiniGrafError>`.
UniFFI generates the language spelling; this template has no language SDK.

```rust
match tx.incoming_refs(target, 100, 10_000)? {
    IncomingRefs::Complete { links, records_examined } => {
        for IncomingRef { source, attribute } in links {
            // Plan any deletes using the complete set, then stage and commit them.
        }
    }
    IncomingRefs::Exhausted { budget, records_examined } => {
        // budget is IncomingRefBudget::Links or ::Records.
        // Retry with larger budgets or abandon the delete.
    }
}
```

The lookup sees earlier writes in this transaction and makes no changes. A
`Complete` result contains `IncomingRef` records with canonical lowercase UUID
`source` strings and `attribute` strings, in no guaranteed order. An empty
`Complete` result means no links were found. `Exhausted` returns **no partial
link list**. Look up the references before staging deletes and proceed only
with `Complete`. If exhausted, retry with higher limits or skip the deletion.
**Exhaustion does not undo earlier staged writes**; an explicit commit still
commits them.

- Both limits are required and cannot be disabled. The accepted
  range is `0..=min(i64::MAX, usize::MAX)`: `2^63-1` on 64-bit targets and `2^32-1`
  on 32-bit targets (including Android's 32-bit ABIs). Zero is a real limit;
  `0, 0` completes empty only when no record needs inspection. Large budgets do
  not allocate proportional memory up front.
- The links limit counts distinct `(source, attribute)` pairs. The records limit
  counts every fact version inspected, including superseded versions, retractions
  and records inspected ahead of the next result. The returned record count never exceeds that budget;
  checkpointing can change the count without changing the links.
- Only stored scalar Ref values count. Keywords (even an alias of the target),
  UUID-looking Strings, refs inside sets and rule-derived facts are excluded.
  Valid time is ignored: future and expired assertions count. The newest assertion
  or retraction decides whether a link is live.
- Invalid UUIDs and negative or unrepresentable budgets give `API-017`. A finished
  transaction gives `API-018` before argument validation. A callback reentering its
  own transaction gives `INT-001` before locking or validation. Storage and decoding
  errors remain errors. Complete, exhausted and `API-017` leave the transaction
  open for further statements, retry, commit or rollback.

## Why not depend on `minigraf-ffi`?

UniFFI's `setup_scaffolding!()` macro generates `extern "C"` symbols in the **final** cdylib
crate. Re-exporting from a crate that already called it causes duplicate symbol errors at
link time. Always embed the scaffolding in your own crate and depend on `minigraf` core
directly. See the existing binding repos (`minigraf-python`, `minigraf-java`, etc.) for
complete examples.

## Bounded updates and typed transaction execution

`tx.execute_with(datalog: String, bindings: HashMap<String, MiniGrafBindValue>) -> Result<String, MiniGrafError>`
uses the existing prepared-query bind forms. Template attribute slots need
`MiniGrafBindValue::Value` containing `MiniGrafValue::Keyword`; cap slots need
`MiniGrafValue::Int64` inside that same bind variant. Custom language wrappers
should expose this method on the existing transaction object, preserving
lifecycle checks before conversion. The consumer script checks its exported
UniFFI symbol; this template does not supply a language SDK.

Literal updates use the transaction's existing `execute`; typed queries and
updates use the method above. Updates run only inside an explicit write
transaction: database-level `execute` rejects them with API-028. Both
`:max-work` and `:max-writes` are required, whether literal integers or integer
slots. Zero is a real cap; large nonnegative caps saturate on 32-bit targets.
Slot names in the bindings omit `$`. Template attribute slots require Keyword
values (a String gives API-024). Ref, Keyword and String retain their stored
types; text containing quotes or Datalog is data.

An update returns `{"ok":true}`; a typed query returns the usual query JSON.
Nothing is staged on failure; earlier statements stay, and a corrected retry
can succeed. Updates read earlier statements but not their own writes. Later
queries and incoming-reference lookups see successful updates before commit.
Commit is explicit; rollback discards the staged changes. Callback reentry is
INT-001 before validation, and a finished transaction is API-018.

Errors retain their codes: PRS-126..129 for update syntax (PRS-127 for missing
budgets), PRS-115 for a negative cap, QRY-016 for exhausted work, QRY-017 for
the write cap, QRY-018 for conflicting assertions/retractions, QRY-019 for a
UDF reached by an update (including through a rule; it is not invoked), and
QRY-020 for an invalid instantiated template. Bind failures are API-022
(missing slot), API-023 (unsupported slot position), and API-024 (wrong kind).
API-025 rejects forbidden overrides, API-019 invalid time windows, and QRY-012
the query memory limit. Typed execution of transact, retract or rule is API-029,
even with empty bindings; unfilled slots through `execute` are API-010.

See the [core update contract](https://github.com/project-minigraf/minigraf/blob/main/docs/superpowers/specs/2026-12-11-1014-public-update-design.md)
and [derived-write budgets](https://github.com/project-minigraf/minigraf/blob/main/docs/CONFIGURATION.md#derived-write-budgets).

## License

MIT OR Apache-2.0
