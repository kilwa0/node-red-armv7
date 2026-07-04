# Copyright 2026 Javier "Kilwacero"
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.FROM arm32v7/debian:bookworm-slim AS node-build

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

LABEL org.opencontainers.image.title="Node-RED ARMv7 for iHost" \
      org.opencontainers.image.description="Node-RED 5 on Debian slim with Node compiled from source for linux/arm/v7" \
      org.opencontainers.image.source="https://github.com/kilwa0/node-red" \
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
