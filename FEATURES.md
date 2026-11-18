# Features

Numbered register of every feature; a number is never reused. Every feature is covered by tests listed in [TESTS.md](TESTS.md); the guard `tests/docs-contract.sh` fails when a feature has no test.

- **F1 — Node.js build stage.** `node` of the current LTS (the major version of the official `node:lts-alpine`, from `mwaeckerlin/build`), `npm` and the JavaScript compiler `nexe` are installed and run as the unprivileged build user in `/app`, with the compile toolchain of `mwaeckerlin/build`, so a build stage installs the dependencies of a `package.json` and runs `npm run build`. The image is build-only and never the final stage of a production image; that stage inherits from `mwaeckerlin/nodejs`.
- **F2 — Compiled application.** The image carries a Node.js that `nexe` has already built from source, stripped and compressed, so `nexe --build --python=$(which python3) -o app main.js` compiles a script into one executable without building Node.js again. That executable runs as the entrypoint of a final stage on `mwaeckerlin/nodejs`, which supplies its shared libraries.
- **F3 — Published for amd64 and arm64.** Every push builds the image natively for both architectures and publishes it under one tag on Docker Hub, with the reusable workflow of `mwaeckerlin/scratch`.
