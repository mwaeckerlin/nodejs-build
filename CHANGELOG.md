- 2026-12-02 **1.0.9**
    - The make job count compares the number of processors as a number, also where awk would compare the value as a string
    - Durations in the documentation keep their hours and minutes on one line

- 2026-12-01 **1.0.8**
    - Publication diagrams show the run-specific architecture tags and explain that these staging tags remain in the registry. Runtime tags keep their existing names.
    - `npm test` tests the image of the build step and builds no image of its own; its second build compiled Node.js again whenever `mwaeckerlin/build` was published during the first one, and the run ended at the 6h job limit
    - Node.js compiles with as many make jobs as processors, at most one per 2GiB of available memory
    - The tests check that a child build reuses the prepared Node.js within 600s

- 2026-12-01 **1.0.7**
    - A push never cancels a run that a person started by hand

- 2026-12-01 **1.0.6**
    - A push cancels the running pipeline of an earlier commit of the same branch

- 2026-12-01 **1.0.5**
    - Documentation separates JavaScript and compiled application examples and explains the runtime libraries required by both

- 2026-11-19 **1.0.4**
    - Node.js 26, the current LTS, from `mwaeckerlin/build`; `nexe` compiles applications against Node.js 26, the version `mwaeckerlin/nodejs` runs

- 2026-09-26 **1.0.3**
    - The architecture of the image is documented, with diagrams
    - Every feature of the image is listed and covered by a test, and the suite checks that the tools run as the build user in `/app`

- 2026-09-26 **1.0.2**
    - The image is published for amd64 and arm64 under one tag, built, tested and published automatically on every change and every week
    - The README example for a compiled application ran the binary through `node`; the binary is now the entrypoint of the final image, and a test builds and runs exactly that example

- 2026-07-17 **1.0.1**
    - Documentation now states the image's role explicitly: build-only, never for deployments — production images end in a runtime base stage as shown in the examples
    - Image build no longer emits warnings (modernized instruction format)
