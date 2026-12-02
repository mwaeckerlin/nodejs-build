# Bugs

## B1: The pipeline compiles Node.js twice and runs into the job limit

Fixed in 1.0.8. The npm script `test:contract` ran `npm run build` before the contract. The reusable workflow builds the image in its step `build` and runs `npm test` afterwards, so the test step built the image once more. That build resolved `FROM mwaeckerlin/build` again; when the parent had been published during the hours of the first build, the cache missed and `nexe --build` compiled Node.js a second time. Run 46554193943 built on `mwaeckerlin/build@sha256:790b187…` for 3h 51min, its test step resolved `sha256:1896fab…` and compiled again until the 6h job limit cancelled both architecture jobs. In addition, `nexe` runs `make` with one job by default, and the build step alone took from 3h 45min to more than 5h 56min per architecture (run 46330520095, amd64, cancelled at 6h inside the first compile).

`npm test` now tests the image the build step built and builds none of its own. The Dockerfile passes `--make=-j${JOBS}` to `nexe --build`, with as many jobs as processors, at most one per 2GiB of available memory, and at least one.

Regressions: `tests/pipeline-contract.sh`, `test_reads_built_image`, `node_compile_runs_parallel` and `make_jobs_bounded_by_memory`; `tests/build-contract.sh`, `child_build_reuses_prepared_node`, builds the child of the README example without cache and ends it after 600s.
