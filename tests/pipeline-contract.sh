#!/usr/bin/env bash
# Pipeline contract: the test step of the reusable workflow compiles no
# Node.js, and the build step compiles it in parallel, within the job limit.
#
# 1. No npm script that `npm test` runs builds the image: the test reads the
#    image the build step built. A second build resolves `FROM mwaeckerlin/build`
#    again, and when the parent was published in between, it compiles Node.js
#    a second time.
# 2. Every `nexe --build` of the Dockerfile passes `--make=-j${JOBS}`, and the
#    awk program that sets JOBS gives as many jobs as processors, at most one
#    per 2GiB of available memory, and at least one.
#
# Usage: tests/pipeline-contract.sh [PROJECT_DIRECTORY]

set -uo pipefail
cd "${1:-$(dirname "$0")/..}" || exit 1

PASS=0
FAIL=0
declare -a FAILED_NAMES

_pass() { PASS=$((PASS + 1)); echo "  PASS  $1"; }
_fail() { FAIL=$((FAIL + 1)); FAILED_NAMES+=("$1"); echo "  FAIL  $1: $2"; }

echo "==> Pipeline contract: no Node.js compile in the test step"

# every script `npm test` reaches, with its pre and post scripts, one per line as `name<TAB>command`
if REACHED=$(node -e '
const scripts = require(process.cwd() + "/package.json").scripts || {};
const seen = new Set();
const walk = (name) => {
  if (seen.has(name) || !(name in scripts)) return;
  seen.add(name);
  walk("pre" + name);
  walk("post" + name);
  const calls = /npm(?:\s+--?[\w-]+(?:[ =]\S+)?)*\s+(?:run(?:-script)?\s+([\w:.-]+)|(test|t|start|stop|restart)\b)/g;
  for (const match of scripts[name].matchAll(calls)) walk(match[1] || (match[2] === "t" ? "test" : match[2]));
};
walk("test");
for (const name of seen) console.log(name + "\t" + scripts[name]);
' 2>&1); then
    BUILDS=$(echo "${REACHED}" | grep -E 'docker[ -]compose (.* )?(build|up .*--build|run .*--build)|docker (buildx |image )?build|buildx bake' | cut -f1 | tr '\n' ' ')
    if [[ -z "${REACHED}" ]]; then
        _fail "test_reads_built_image" "package.json has no test script"
    elif [[ -n "${BUILDS// /}" ]]; then
        _fail "test_reads_built_image" "npm test builds the image in: ${BUILDS}"
    else
        _pass "test_reads_built_image"
    fi
else
    _fail "test_reads_built_image" "package.json cannot be read: ${REACHED}"
fi

COMPILES=$(grep -E 'nexe .*--build' Dockerfile)
UNBOUNDED=$(echo "${COMPILES}" | grep -vF -- '--make=-j${JOBS}')
if [[ -z "${COMPILES}" ]]; then
    _fail "node_compile_runs_parallel" "the Dockerfile has no nexe --build"
elif [[ -n "${UNBOUNDED}" ]]; then
    _fail "node_compile_runs_parallel" "nexe --build without --make=-j\${JOBS}: ${UNBOUNDED}"
else
    _pass "node_compile_runs_parallel"
fi

# the awk program of the Dockerfile, run on meminfo fixtures: processors, MemAvailable in kB, expected jobs
PROGRAM=$(sed -nE "s/.*JOBS=\\\$\(awk -v cpus=\"\\\$\(nproc\)\" '([^']+)' \/proc\/meminfo\).*/\1/p" Dockerfile)
if [[ -z "${PROGRAM}" ]]; then
    _fail "make_jobs_bounded_by_memory" "the Dockerfile sets no JOBS with awk from /proc/meminfo"
else
    WRONG=""
    while read -r CPUS AVAILABLE EXPECTED; do
        if [[ "${AVAILABLE}" == "-" ]]; then
            MEMINFO="MemTotal:       16384000 kB"
        else
            MEMINFO="MemAvailable:   ${AVAILABLE} kB"
        fi
        GOT=$(echo "${MEMINFO}" | awk -v cpus="${CPUS}" "${PROGRAM}")
        [[ "${GOT}" == "${EXPECTED}" ]] || WRONG="${WRONG} cpus=${CPUS},available=${AVAILABLE}:${GOT:-empty}!=${EXPECTED}"
    done <<EOF
4 1048576 1
4 3145728 1
4 16777216 4
16 15347812 7
16 67108864 16
4 - 1
EOF
    if [[ -n "${WRONG}" ]]; then
        _fail "make_jobs_bounded_by_memory" "${WRONG}"
    else
        _pass "make_jobs_bounded_by_memory"
    fi
fi

echo ""
echo "==> Pipeline contract results: ${PASS} passed, ${FAIL} failed"
if [[ ${FAIL} -gt 0 ]]; then
    echo "==> Failed contracts: ${FAILED_NAMES[*]}"
    exit 1
fi
