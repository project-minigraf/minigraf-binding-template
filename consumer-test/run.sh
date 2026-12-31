#!/usr/bin/env bash
# Consumer test: installs this binding into an empty project through its
# package manager, as a user does, and runs the README quick start
# (consumer-test/quickstart.<ext>) and the consumer contract.
#
#   run.sh local <dist-dir> <version>   from the artifacts package.yml built
#   run.sh registry <version>           from the public registry, after publish
#
# The contract every binding checks, and exits non-zero if any part fails:
#   - in memory: a transact, then a query that returns the transacted value;
#   - file-backed: transact into a new .graph file, close, reopen, query;
#   - the error type: an invalid command raises the binding's error type, and
#     its message carries the error code ("[PRS-001] ...");
#   - the installed version is <version>.
#
# TODO(binding): fill in the three TODO blocks below. See minigraf-python,
# minigraf-node or minigraf-c for complete examples.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# wait_for <seconds> <command...>: run the command every 30 s until it succeeds.
# Registries can take minutes to serve a new version.
wait_for() {
  local limit="$1"; shift
  local start=$SECONDS
  until "$@"; do
    if (( SECONDS - start >= limit )); then
      echo "::error::gave up after ${limit}s waiting for: $*"
      return 1
    fi
    sleep 30
  done
}

# Resolve the dist directory before leaving the caller's directory.
if [ "${1:-}" = local ]; then DIST="$(cd "$2" && pwd)"; fi

APP="$(mktemp -d)"
trap 'rm -rf "$APP"' EXIT
cd "$APP"

case "${1:-}" in
  local)
    VERSION="$3"
    # TODO(binding): install the artifacts in $DIST into a fresh project in
    # $APP with your package manager (pip install --no-index --find-links,
    # npm install <tgz>, a Gradle mavenLocal-style repo, ...). The template's
    # placeholder checks the files built by package.yml without installing them.
    for f in libminigraf_ffi.so LICENSE-MIT LICENSE-APACHE; do
      [ -f "$DIST/$f" ] || { echo "::error::$DIST has no $f"; exit 1; }
    done
    [ "$(cat "$DIST/VERSION")" = "$VERSION" ] || { echo "::error::dist is not version $VERSION"; exit 1; }
    # Check that the library exports the override-list function, the prepared-query
    # limit setters (minigraf#872), the incoming-reference lookup and the versions.
    SYMBOLS="$(nm -D --defined-only "$DIST/libminigraf_ffi.so")"
    for sym in func_overridable_defaults \
        method_minigrafpreparedquery_with_max_derived_facts \
        method_minigrafpreparedquery_with_query_memory_limit \
        method_minigrafpreparedquery_with_max_iterations \
        method_minigrafwritetransaction_incoming_refs \
        method_minigrafwritetransaction_execute_with \
        method_minigrafwritetransaction_commit_with_version \
        method_minigrafcursor_snapshot_version; do
      grep -q " uniffi_minigraf_ffi_fn_$sym\$" <<<"$SYMBOLS" \
        || { echo "::error::libminigraf_ffi.so does not export $sym"; exit 1; }
    done
    for sym in RECORD_INCOMINGREF ENUM_INCOMINGREFBUDGET ENUM_INCOMINGREFS; do
      grep -q " UNIFFI_META_MINIGRAF_FFI_$sym\$" <<<"$SYMBOLS" \
        || { echo "::error::libminigraf_ffi.so does not export $sym"; exit 1; }
    done
    echo "template placeholder: dist-native holds version $VERSION"
    exit 0
    ;;
  registry)
    VERSION="$2"
    # TODO(binding): a check that the registry serves $VERSION, for example
    #   published() { [ "$(npm view "<package>@$VERSION" version 2>/dev/null)" = "$VERSION" ]; }
    #   wait_for 600 published
    # then install <package>==$VERSION into $APP.
    echo "::error::registry mode is not filled in for this binding"
    exit 1
    ;;
  *)
    echo "usage: $0 local <dist-dir> <version> | registry <version>" >&2
    exit 2
    ;;
esac

# TODO(binding): check the installed version, copy "$HERE"/quickstart.<ext>
# and the contract test into $APP, and run them.
