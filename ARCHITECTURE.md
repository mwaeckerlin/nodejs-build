# Architecture of mwaeckerlin/nodejs-build

- **Reader:** maintainers of this repository and authors of Node.js images whose build stage uses it
- **Content:** the build-only Node.js image with the prepared JavaScript compiler, as built

## 1. Introduction and Goals

### 1.1 Requirements Overview

A Node.js image author starts a build stage with `FROM mwaeckerlin/nodejs-build`, copies the package manifests and installs dependencies before adding and compiling the sources. The final stage on `mwaeckerlin/nodejs` receives `dist` and the production dependencies. Alternatively, `nexe --build --python=$(which python3) -o app dist/src/main.js` produces one executable, which becomes that final stage's entrypoint. This build-only image is published for amd64 and arm64 on the [image registry](#image-registry). [FEATURES.md](FEATURES.md) lists the supported behaviour.

### 1.2 Quality Goals

1. **Fast compiled builds:** `nexe --build` in a child image uses the Node.js the image has compiled and does not compile it again.
2. **Unprivileged build:** the tools run as the build user `coder` in `/app`.
3. **Runs on the runtime base:** a compiled executable runs on `mwaeckerlin/nodejs`.

### 1.3 Stakeholders

- **Image author:** builds his service in a stage on this image.

## 2. Architecture Constraints

### 2.1 Technical Constraints

- The parent is `mwaeckerlin/build`, which brings `node`, `npm`, `python3`, the compile toolchain and `upx`.
- The compilation of Node.js from source needs more disk than a runner of the [CI service](#ci-service) has free, so the caller sets `free-disk: true`; the first build takes more than an hour per architecture.
- The image is never the final stage of a production image.

### 2.2 Organisational Constraints

- The image is built and published by the reusable workflow of `mwaeckerlin/scratch`.

## 3. Context and Scope

### 3.1 Business Context

Service images select this build environment with `FROM`. Their application sources and runtime configuration remain in their own repositories.

### 3.2 Technical Context

The build installs `nexe` from the [npm package registry](#npm-package-registry), and `nexe` downloads the source of Node.js from the [Node.js source download](#nodejs-source-download).

## 4. Solution Strategy

The Dockerfile compiles a one-line script once with `nexe --build`; that compiles Node.js from source into `~/.nexe`. The compiled `node` is stripped with `strip` and compressed with `upx --lzma`, and the script's output `app` is removed. A child image then finds the prepared Node.js in `~/.nexe` and only links its own script.

## 5. Building Block View

### 5.1 Whitebox Overall System

![Building blocks](building-blocks.svg)

<details>
<summary>PlantUML source</summary>

```plantuml
@startuml building-blocks
left to right direction
package "mwaeckerlin" {
  [mwaeckerlin/build] as parent
  package "Image mwaeckerlin/nodejs-build" {
    [nexe] as nexe
    [prepared Node.js in ~/.nexe] as prepared
  }
}
package "npm package registry" [[#npm-package-registry]] {
  [package nexe] as pkg
}
package "Node.js source download" [[#nodejs-source-download]] {
  [Node.js source] as src
}
package "Image registry" [[#image-registry]] {
  [image tags] as tags
}
parent --> nexe : FROM
pkg --> nexe : npm i -g nexe
src --> prepared : nexe --build
nexe --> prepared : compile, strip, upx
prepared --> tags : published by the workflow
@enduml
```

</details>

### 5.2 Build Steps

| Step | User | Effect |
| --- | --- | --- |
| `npm i -g nexe` | `root` | the compiler on the `PATH` |
| `nexe --clean` | `coder` | an empty `~/.nexe` |
| `nexe --build --make=-j<jobs>` | `coder` | Node.js compiled from source into `~/.nexe/*/out/Release/node`, with as many make jobs as processors, at most one per 2GiB of available memory |
| `strip -s …`, `upx --lzma` | `coder` | the compiled `node` smaller |
| `rm app` | `coder` | the output of the one-line script removed from `/app` |

## 6. Runtime View

### 6.1 Compiled Build of a Child Image

1. The child's build stage runs `nexe --build --python=$(which python3) -o app <script>` as `coder` in `/app`.
2. `nexe` takes the prepared Node.js from `~/.nexe` and writes the executable `/app/app`.
3. The final stage on `mwaeckerlin/nodejs` copies `/app/app` and sets it as `ENTRYPOINT`; the runtime base supplies its shared libraries.

## 7. Deployment View

### 7.1 Publishing Infrastructure

Architecture tags include the GitHub run ID: `latest-run<run-id>-amd64` and `latest-run<run-id>-arm64`. Other image variants use the same pattern. These staging tags remain in the registry after publication; the published runtime tags keep their existing names.

![Deployment](deployment.svg)

<details>
<summary>PlantUML source</summary>

```plantuml
@startuml deployment
left to right direction
node "CI service" [[#ci-service]] {
  node "runner ubuntu-24.04, free-disk" as amd
  node "runner ubuntu-24.04-arm, free-disk" as arm
  node "runner deploy" as join
}
node "Image registry" [[#image-registry]] {
  artifact "latest-run<run-id>-amd64" as ta
  artifact "latest-run<run-id>-arm64" as tr
  artifact "latest, YYYYMMDD, version" as all
}
amd --> ta : push
arm --> tr : push
join --> all : join architectures
@enduml
```

</details>

Each runner removes the preinstalled SDKs, builds the image natively, runs `npm test` and pushes its architecture tag; the deploy job joins both under every tag once both are green. `npm test` tests the image that the build step built and builds no image of its own: a second build resolves `FROM mwaeckerlin/build` again and compiles Node.js a second time when the parent was published in between.

## 8. Cross-cutting Concepts

### 8.1 Build User

Everything after the installation of `nexe` runs as `coder`, so `~/.nexe` and `/app` belong to the user that the child's build stage runs as.

## 9. Architecture Decisions

### 9.1 Compile Node.js in the Image

Compiling Node.js once in this image moves more than an hour of work out of every child build; the price is the build time of this image after every change of its sources.

## 10. Quality Requirements

### 10.1 Quality Scenarios

| Scenario | Measure |
| --- | --- |
| A build stage uses the tools | `tests/build-contract.sh`: `node`, `npm`, `nexe` run as `coder` in `/app` |
| A child compiles a script | `tests/build-contract.sh`: the executable of the README example runs on `mwaeckerlin/nodejs` and prints `compiled 42` |
| A child reuses the prepared Node.js | `tests/build-contract.sh`: the child build without cache ends within 600s |
| The test step compiles no Node.js | `tests/pipeline-contract.sh`: no script of `npm test` builds an image |
| The build step compiles in parallel | `tests/pipeline-contract.sh`: `nexe --build` passes `--make=-j${JOBS}`, and the job count follows processors and available memory |

## 11. Risks and Technical Debt

### 11.1 Build Time

A change of a parent image or the rebuild after seven days compiles Node.js again, more than an hour per architecture on the runners of the [CI service](#ci-service). With one make job, the build step took from 3h 45min to more than 5h 56min per architecture, and the runners end a job after 6h; the build therefore runs as many make jobs as processors, bounded by the available memory.

### 11.2 Left-over Manifest

`package.json.off` is a left-over of version 1.0.0 that no script reads.

## 12. Glossary

### 12.1 Terms

| Term | Definition |
| --- | --- |
| <a id="build-stage"></a>Build stage | a `FROM` of a multi-stage Dockerfile whose result is not published, only copied from |
| <a id="prepared-nodejs"></a>Prepared Node.js | the Node.js that `nexe --build` compiled into `~/.nexe`, which every later `nexe --build` links against |

### 12.2 External Functions

| Logical designation | Description | Company in the UK | Company in Switzerland |
| --- | --- | --- | --- |
| <a id="npm-package-registry"></a>npm package registry | serves the package `nexe`, registry.npmjs.org | npm, Inc. (GitHub, USA) | npm, Inc. (GitHub, USA) |
| <a id="nodejs-source-download"></a>Node.js source download | serves the source archives of Node.js that `nexe` compiles, nodejs.org | OpenJS Foundation (USA) | OpenJS Foundation (USA) |
| <a id="image-registry"></a>Image registry | stores and serves the published images, Docker Hub | Docker, Inc. (USA) | Docker, Inc. (USA) |
| <a id="ci-service"></a>CI service | runs the workflow on native amd64 and arm64 runners, GitHub Actions | GitHub, Inc. (USA) | GitHub, Inc. (USA) |
