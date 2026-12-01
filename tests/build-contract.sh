#!/usr/bin/env bash
# Build contract: the build image builds Node.js applications, the way the
# README shows it.
#
# `node`, `npm` and `nexe` run as the build user in /app; and the compiled way of the README
# works end to end: a child image compiles a script with nexe against the
# Node.js the image prepared, the result runs on the mwaeckerlin/nodejs runtime
# base with the binary as its entrypoint.
#
# Usage: tests/build-contract.sh IMAGE

set -uo pipefail

IMAGE="${1:?usage: tests/build-contract.sh IMAGE}"
CHILD="${IMAGE%%:*}-build-contract-child"
CONTEXT=$(mktemp -d)
trap 'rm -rf "${CONTEXT}"; docker image rm -f "${CHILD}" > /dev/null 2>&1' EXIT

PASS=0
FAIL=0
declare -a FAILED_NAMES

_pass() { PASS=$((PASS + 1)); echo "  PASS  $1"; }
_fail() { FAIL=$((FAIL + 1)); FAILED_NAMES+=("$1"); echo "  FAIL  $1: $2"; }

echo "==> Build contract: Node.js build image"

if ! docker image inspect "${IMAGE}" > /dev/null 2>&1; then
    _fail "${IMAGE}_image_exists" "image not built — run 'npm run build' first"
else
    for tool in node npm nexe; do
        if docker run --rm --pull=never "${IMAGE}" sh -c "command -v ${tool}" > /dev/null 2>&1; then
            _pass "tool_${tool}"
        else
            _fail "tool_${tool}" "not installed"
        fi
    done

    WHO=$(docker run --rm --pull=never "${IMAGE}" sh -c 'id -un; pwd' 2>&1 | tr '\n' ' ')
    if [[ "${WHO}" == "coder /app " ]]; then
        _pass "runs_as_build_user_in_app"
    else
        _fail "runs_as_build_user_in_app" "user and directory are '${WHO}'"
    fi

    # the node of the official LTS image node:lts-alpine, pulled once
    docker image inspect node:lts-alpine > /dev/null 2>&1 || docker pull -q node:lts-alpine > /dev/null
    LTS=$(docker image inspect --format '{{range .Config.Env}}{{println .}}{{end}}' node:lts-alpine 2>/dev/null | sed -n 's/^NODE_VERSION=//p')
    NODE_VERSION_VALUE=$(docker run --rm --pull=never "${IMAGE}" node -p process.versions.node 2>&1)
    if [[ -n "${LTS}" && "${NODE_VERSION_VALUE}" == "${LTS%%.*}."* ]]; then
        _pass "node_is_current_lts"
    else
        _fail "node_is_current_lts" "node ${NODE_VERSION_VALUE}, LTS «${LTS}» (docker pull node:lts-alpine)"
    fi

    printf 'console.log("compiled " + (6 * 7))\n' > "${CONTEXT}/main.js"
    cat > "${CONTEXT}/Dockerfile" <<EOF
FROM ${IMAGE} AS build
ADD --chown=\${BUILD_USER} main.js main.js
RUN nexe --build --python=\$(which python3) -o app main.js

FROM mwaeckerlin/nodejs AS production
COPY --from=build /app/app /app/app
ENTRYPOINT ["/app/app"]
CMD []
EOF
    # reusing the prepared Node.js takes seconds, compiling it takes hours; --no-cache runs nexe every time
    CHILD_LIMIT=600
    BUILD=$(timeout "${CHILD_LIMIT}" docker build --no-cache --quiet -t "${CHILD}" "${CONTEXT}" 2>&1)
    STATUS=$?
    if [[ ${STATUS} -eq 124 ]]; then
        _fail "child_build_reuses_prepared_node" "the child build ran past ${CHILD_LIMIT}s: nexe compiles Node.js again"
        _fail "compiled_app_runs_on_runtime_base" "child image not built"
    elif [[ ${STATUS} -ne 0 ]]; then
        _fail "compiled_app_runs_on_runtime_base" "child image does not build: ${BUILD}"
    else
        _pass "child_build_reuses_prepared_node"
        OUT=$(docker run --rm --pull=never "${CHILD}" 2>&1)
        if [[ "${OUT}" == "compiled 42" ]]; then
            _pass "compiled_app_runs_on_runtime_base"
        else
            _fail "compiled_app_runs_on_runtime_base" "${OUT}"
        fi
    fi
fi

echo ""
echo "==> Build contract results: ${PASS} passed, ${FAIL} failed"
if [[ ${FAIL} -gt 0 ]]; then
    echo "==> Failed contracts: ${FAILED_NAMES[*]}"
    exit 1
fi
