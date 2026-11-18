# NodeJS Build Environment

Docker image to build NodeJS applications. **Not for deployments** — use this image only in build stages of a multi-stage Dockerfile; the final stage of a production image inherits from [mwaeckerlin/nodejs](https://github.com/mwaeckerlin/nodejs), also for a compiled binary, which needs its shared libraries, as shown in the examples below. Node.js is the current LTS, the same major version as in [mwaeckerlin/nodejs](https://github.com/mwaeckerlin/nodejs), and comes from [mwaeckerlin/build](https://github.com/mwaeckerlin/build).

## The Classic Way

Docker image to build your NodeJS or React application. E.g. you could do in your Dockerfile to build a NestJS application (`dist`) that includes a React frontend (`build`), so here's an example on how to create an optimized docker image:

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

The default `CMD` fits to the output of [mwaeckerlin/schematics](https://github.com/mwaeckerlin/schematics)).

See also: [mwaeckerlin/nodejs](https://github.com/mwaeckerlin/nodejs)


## Use Compiled JavaScript

Project [nexe](https://github.com/nexe/nexe) provides a JavaScript compiler to generate a single optimized all inclusive executable target file. So we can build the final image from scratch and copy only this target, e.g.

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

All features are listed in [FEATURES.md](FEATURES.md), all tests in [TESTS.md](TESTS.md), the architecture in [ARCHITECTURE.md](ARCHITECTURE.md). `npm test` checks that every feature has a test, builds the image and runs `tests/build-contract.sh`: `node`, `npm` and `nexe` run as the build user in `/app`, and a script compiled the way shown above runs on `mwaeckerlin/nodejs`. The image is built and published for `linux/amd64` and `linux/arm64` by the reusable workflow of [mwaeckerlin/scratch](https://github.com/mwaeckerlin/scratch#publishing-on-docker-hub); the first build compiles Node.js from source and takes more than an hour per architecture.
