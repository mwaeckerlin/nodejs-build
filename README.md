# Node.js build environment

**Build Node.js applications and reuse the prepared compiler runtime.**

`mwaeckerlin/nodejs-build` adds the JavaScript compiler `nexe` and a Node.js runtime compiled from source to [mwaeckerlin/build](https://github.com/mwaeckerlin/build). It uses the current Node.js LTS, with the same major version as [mwaeckerlin/nodejs](https://github.com/mwaeckerlin/nodejs).

## Image authors

This is a **build-only image**. Use [mwaeckerlin/nodejs](https://github.com/mwaeckerlin/nodejs) for the final production stage. This also applies to a compiled binary, which needs the shared libraries supplied by the runtime image.

### JavaScript applications

For a Node.js application, keep production dependencies in their own stage and install development dependencies in the stage that compiles the sources. This example copies the server output from `dist`; a React frontend also needs its generated `build` directory copied to the location its server serves.

```Dockerfile
# install only dependencies,
# not devDependencies for the final image
# only copy the necessary files, so a
# rebuild is rarely required and cache
# can be reused
FROM mwaeckerlin/nodejs-build AS modules
ADD --chown=${BUILD_USER} package.json package.json
ADD --chown=${BUILD_USER} package-lock.json package-lock.json
RUN NODE_ENV=production npm install

# install additional devDependencies and build
FROM modules AS build
RUN NODE_ENV=development npm install
# import all sources only here where we need them
# .dockerignore excludes what you don't need
# such as Dockerfile or README.md, LICENSE, etc.
ADD --chown=${BUILD_USER} . .
RUN NODE_ENV=production npm run build

# now in final step, bring all together
# import the smaller node_modules from first step
# normally the build target is in dist or build
FROM mwaeckerlin/nodejs AS production
EXPOSE 4000
COPY --from=build /app/dist /app/dist
COPY --from=modules /app/node_modules node_modules
```

The default `CMD` runs `/app/dist/src/main`, matching the output of [mwaeckerlin/schematics](https://github.com/mwaeckerlin/schematics).

See also: [mwaeckerlin/nodejs](https://github.com/mwaeckerlin/nodejs)


### Compiled applications

[nexe](https://github.com/nexe/nexe) compiles JavaScript into one executable. The image already contains the compiled Node.js runtime, so child builds can reuse it. The final image copies the resulting executable onto the Node.js runtime base:

```Dockerfile
# only copy the necessary files, so a
# rebuild is rarely required and cache
# can be reused
FROM mwaeckerlin/nodejs-build AS build
ADD --chown=${BUILD_USER} package.json package.json
ADD --chown=${BUILD_USER} package-lock.json package-lock.json
RUN npm install
# import all sources only here where we need them
# .dockerignore excludes what you don't need
# such as Dockerfile or README.md, LICENSE, etc.
ADD --chown=${BUILD_USER} . .
RUN npm run build
# now let's compile the dist,
# if the main start file is in dist/src/main.js:
RUN nexe --build --python=$(which python3) -o app dist/src/main.js

# the final image is the Node.js runtime base, whose shared libraries
# the compiled binary needs; the binary replaces its entrypoint node
FROM mwaeckerlin/nodejs AS production
ENV CONTAINERNAME="my-application"
EXPOSE 4000
COPY --from=build /app/app /app/app
ENTRYPOINT ["/app/app"]
CMD ["--trace-uncaught"]
```

## Development

```bash
npm run build
npm test
```

All features are listed in [FEATURES.md](FEATURES.md), all tests in [TESTS.md](TESTS.md), the architecture in [ARCHITECTURE.md](ARCHITECTURE.md). `npm run build` builds the image. `npm test` checks that every feature has a test, runs `tests/pipeline-contract.sh` and then tests the built image with `tests/build-contract.sh`: `node`, `npm` and `nexe` run as the build user in `/app`, and a script compiled the way shown above runs on `mwaeckerlin/nodejs` without compiling Node.js again. `npm test` builds no image, so it tests the image of the last `npm run build`. The image is built and published for `linux/amd64` and `linux/arm64` by the reusable workflow of [mwaeckerlin/scratch](https://github.com/mwaeckerlin/scratch#publishing-on-docker-hub); the first build compiles Node.js from source and takes more than an hour per architecture.
