# Tests

Register of all tests, sorted by the [FEATURES.md](FEATURES.md) number each test covers. `npm test` runs everything; the guard `tests/docs-contract.sh` fails when a feature has no test entry here.

## Image contract

- **F1** `tests/build-contract.sh` › tool_node, tool_npm, tool_nexe, runs_as_build_user_in_app — `node`, `npm` and `nexe` run in the image, as the build user `coder` in `/app`.
- **F1** `tests/build-contract.sh` › node_is_current_lts — `node` has the major version of `NODE_VERSION` in `node:lts-alpine` (regression: 24.22.3 from `mwaeckerlin/build`, while the LTS was 26).
- **F2** `tests/build-contract.sh` › compiled_app_runs_on_runtime_base — a child image compiles a script with `nexe --build` the way the README shows it, and its final stage on `mwaeckerlin/nodejs` runs the executable as entrypoint and prints the result of the script.
- **F2** `tests/build-contract.sh` › child_build_reuses_prepared_node — the child build of the README example, built without cache, ends within 600s, so `nexe` reuses the prepared Node.js and does not compile it again (bad case: the build runs past the limit).

## Workflow contract

- **F2** `tests/pipeline-contract.sh` › node_compile_runs_parallel — every `nexe --build` in the Dockerfile passes `--make=-j${JOBS}` (regression: with one make job the build step took more than 5h 56min per architecture on the CI runners).
- **F2** `tests/pipeline-contract.sh` › make_jobs_bounded_by_memory — the awk program of the Dockerfile, run on meminfo fixtures, gives as many jobs as processors, at most one per 2GiB of available memory, and one job where memory is short or `MemAvailable` is missing (bad case: an empty value would make `make -j` unbounded).
- **F3** `tests/pipeline-contract.sh` › test_reads_built_image — no npm script that `npm test` reaches, pre and post scripts included, builds an image, so the test step tests the image of the build step (regression: `npm run build` inside `test:contract` resolved a newly published `mwaeckerlin/build` and compiled Node.js a second time, until the 6h job limit ended the run).
- **F3** `tests/workflow-contract.sh` of `mwaeckerlin/scratch` — the reusable workflow selects exactly the images a repository publishes; this repository calls it from `.github/workflows/docker.yml`.
