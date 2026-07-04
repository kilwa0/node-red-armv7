# node-red-armv7

Node-RED 5 for ARMv7 on Debian, built from source for SONOFF iHost and other compatible 32-bit systems.

This repository provides a Docker image for `linux/arm/v7` that builds Node.js from source and packages Node-RED 5 on top of a Debian slim runtime. The goal is to keep a viable ARMv7 path for platforms where upstream prebuilt container images or runtime binaries are no longer readily available.[1][2]

## Scope

This project is intentionally narrow:

- Target architecture: `linux/arm/v7`.
- Runtime base: Debian slim.
- Node-RED: version 5.x.
- Default runtime user: UID/GID `1001`.
- Default persistent data path: `/data`.

Node-RED is released under the Apache License 2.0.[1] Debian documents the Debian Free Software Guidelines and includes common free software licenses such as Apache and MIT in its ecosystem.[3][4] Node.js is released under the MIT license.[5]

## Why this exists

Node-RED 5 requires Node.js 22 or newer and recommends Node 24.[6][7] At the same time, ARMv7 support has become increasingly awkward in modern upstream container supply chains, especially for turnkey images intended for generic Docker pulls. This repository keeps the build path explicit by compiling Node.js from source for ARMv7 and then assembling a lean runtime image for Node-RED.[8][9]

## Design goals

- Preserve a practical ARMv7 path for Node-RED 5.[6][7]
- Avoid depending on long-term availability of upstream prebuilt ARMv7 runtime images.
- Keep the runtime image small and predictable using multi-stage builds, a slim Debian base, and removal of package manager metadata in the same layer.[10]
- Run Node-RED as a non-root user by default using Docker's `USER` mechanism.[11][12]
- Make the image suitable for platforms that expect a `latest` tag and do not expose advanced runtime options.

## Image behavior

The final image is designed to:

- build Node.js from source in a dedicated builder stage,[8]
- install Node-RED in a separate build stage,
- copy only the required runtime artifacts into the final image,[10]
- run as UID/GID `1001:1001` by default using `USER`,[11][12]
- expose port `1880`,
- store persistent application data under `/data`.

`/data` is declared as a volume path in the image so a Docker-managed volume can be attached by the runtime. Docker named volumes are commonly initialized from the existing contents of that path in the image, which is why the directory is created and owned by the intended runtime UID before declaring the volume.[13]

## Repository contents

A typical repository layout can be kept as follows:

```text
.
├── Dockerfile
├── LICENSE
├── README.md
├── .dockerignore
├── package.json
└── flows.json
```

## Suggested Dockerfile

```dockerfile
FROM arm32v7/debian:bookworm-slim AS node-build

ARG NODE_VERSION=24.14.1

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    xz-utils \
    python3 \
    build-essential \
    git \
    perl \
    pkg-config \
    libssl-dev \
    zlib1g-dev \
    libicu-dev \
    libbrotli-dev \
    libnghttp2-dev \
    libc-ares-dev \
    libsqlite3-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /usr/src

RUN curl -fsSLO https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}.tar.xz \
    && tar -xJf node-v${NODE_VERSION}.tar.xz \
    && cd node-v${NODE_VERSION} \
    && ./configure \
    && make -j2 \
    && make install \
    && strip /usr/local/bin/node || true \
    && rm -rf /usr/src/node-v${NODE_VERSION} /usr/src/node-v${NODE_VERSION}.tar.xz

FROM arm32v7/debian:bookworm-slim AS nodered-build

ARG NR_VERSION=5.0.0

COPY --from=node-build /usr/local /usr/local

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    python3 \
    build-essential \
    git \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /usr/src/node-red

RUN npm install --unsafe-perm --omit=dev --no-update-notifier --no-fund --no-audit node-red@${NR_VERSION} \
    && npm rebuild \
    && npm cache clean --force \
    && rm -rf /root/.npm /tmp/*

FROM arm32v7/debian:bookworm-slim AS app

LABEL org.opencontainers.image.title="Node-RED ARMv7" \
      org.opencontainers.image.description="Node-RED 5 on Debian slim with Node.js built from source for linux/arm/v7" \
      org.opencontainers.image.licenses="Apache-2.0"

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    tzdata \
    tini \
    && rm -rf /var/lib/apt/lists/*

COPY --from=node-build /usr/local /usr/local
COPY --from=nodered-build /usr/src/node-red /usr/src/node-red

RUN groupadd -g 1001 node-red \
    && useradd -r -u 1001 -g 1001 -d /data -s /usr/sbin/nologin node-red \
    && mkdir -p /data \
    && chown -R 1001:1001 /usr/src/node-red /data \
    && chmod 0755 /data /usr/src/node-red

WORKDIR /usr/src/node-red

ENV NODE_ENV=production \
    NODE_PATH=/usr/src/node-red/node_modules:/data/node_modules \
    PATH=/usr/src/node-red/node_modules/.bin:/usr/local/bin:${PATH} \
    FLOWS=flows.json

VOLUME ["/data"]

EXPOSE 1880

USER 1001:1001

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -fsS http://127.0.0.1:1880/ >/dev/null || exit 1

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["node", "/usr/src/node-red/node_modules/node-red/red.js", "/data/flows.json"]
```

## Minimal project files

`package.json`

```json
{
  "name": "node-red-armv7",
  "private": true,
  "dependencies": {
    "node-red": "5.0.0"
  }
}
```

`flows.json`

```json
[]
```

`.dockerignore`

```text
.git
.gitignore
README.md
LICENSE
node_modules
npm-debug.log
Dockerfile.*
*.tar
*.tar.xz
```

## Build

The image should be published with a semantic tag and with `latest`, because Docker defaults to `latest` when no tag is specified.[14][15] If a platform such as iHost pulls only `latest`, that tag must resolve to an image manifest that includes `linux/arm/v7`.[16][17]

```bash
docker buildx build \
  --platform linux/arm/v7 \
  --build-arg NODE_VERSION=24.14.1 \
  --build-arg NR_VERSION=5.0.0 \
  --tag docker.io/kilwa0/node-red:5.0.0-armv7-source \
  --tag docker.io/kilwa0/node-red:latest \
  --push \
  --progress=plain \
  .
```

## Verify the published manifest

Use `docker buildx imagetools inspect` to confirm that the published `latest` tag includes `linux/arm/v7`.[17][18]

```bash
docker buildx imagetools inspect docker.io/kilwa0/node-red:latest
```

## Run

A minimal runtime example is:

```bash
docker run -d \
  --name node-red \
  --restart unless-stopped \
  -p 1880:1880 \
  -v node_red_data:/data \
  -e TZ=Europe/Madrid \
  docker.io/kilwa0/node-red:latest
```

The image is intended to run without manual `--user` intervention because the default runtime user is already set in the Dockerfile.[11][12]

## License and open source stance

This repository should remain open source and should not attempt to narrow the freedoms already granted by upstream projects. Node-RED is Apache-2.0 licensed,[1] Node.js is MIT licensed,[5] and Debian's free software framework is based on the Debian Free Software Guidelines.[3][2][4]

For the repository's own original files, a permissive license that is compatible with the upstream components and preserves attribution requirements is appropriate. Apache License 2.0 is a strong fit because it is the license used by Node-RED itself and it preserves notices while remaining clearly open source.[1][19]

This repository only licenses its own original content, such as the Dockerfile, scripts, and documentation. It does not relicense Node-RED, Node.js, Debian, or any other upstream dependency. Their original licenses continue to apply to their respective components.[1][3][5]

## Recommended repository license

Use **Apache License 2.0** for this repository.

Why this is a good fit:

- It is an OSI-approved open source license and is commonly used in Debian-compatible free software ecosystems.[3][4]
- It matches Node-RED's own license, reducing friction when presenting the project to the community.[1]
- It preserves copyright and license notices and includes an explicit patent grant.[1]
- It does not interfere with the original licenses of upstream dependencies, which remain in force for those components.[1][5]

## Compliance notes

When redistributing this image or derivative work:

- preserve the Apache-2.0 notice for repository-owned files,[1]
- keep upstream notices intact where required by their licenses,[1][5]
- avoid implying that upstream projects endorse this repository unless they explicitly do so,
- document significant local modifications to the build or packaging process.

## Status

This repository is best understood as an ARMv7-focused packaging and build effort for Node-RED, not as a fork of the Node-RED application itself. The emphasis is on compatibility, reproducibility, and respectful reuse of upstream open source software under its original licenses.[1][5]