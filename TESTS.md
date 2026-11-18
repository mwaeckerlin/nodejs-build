# Tests

Register of all tests, sorted by the [FEATURES.md](FEATURES.md) number each test covers. `npm test` runs everything; the guard `tests/docs-contract.sh` fails when a feature has no test entry here.

## Image contract

- **F1** `tests/build-contract.sh` › tool_node, tool_npm, tool_nexe, runs_as_build_user_in_app — `node`, `npm` and `nexe` run in the image, as the build user `coder` in `/app`.
- **F1** `tests/build-contract.sh` › node_is_current_lts — `node` has the major version of `NODE_VERSION` in `node:lts-alpine` (regression: 24.22.3 from `mwaeckerlin/build`, while the LTS was 26).
- **F2** `tests/build-contract.sh` › compiled_app_runs_on_runtime_base — a child image compiles a script with `nexe --build` the way the README shows it, and its final stage on `mwaeckerlin/nodejs` runs the executable as entrypoint and prints the result of the script.

## Workflow contract

- **F3** `tests/workflow-contract.sh` of `mwaeckerlin/scratch` — the reusable workflow selects exactly the images a repository publishes; this repository calls it from `.github/workflows/docker.yml`.
