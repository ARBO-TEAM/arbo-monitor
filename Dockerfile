FROM oven/bun:1-alpine AS web
WORKDIR /src/web
COPY web/package.json web/bun.lock ./
RUN bun install --frozen-lockfile
COPY static /src/static
COPY web/build.ts web/tsconfig.json web/components.json ./
COPY web/src ./src
RUN bun run build \
    && find /src/web/dist/assets \( -name '*.br' -o -name '*.gz' \) -delete

FROM debian:bookworm-slim AS builder
ARG BLOOD_VERSION=0.0.22
ARG BLOOD_URL=https://github.com/anomalyco/blood/releases/download/v${BLOOD_VERSION}/blood-${BLOOD_VERSION}-linux-x86_64.tar.gz
ARG BLOOD_SHA256=f2189452575967f00d754e8a9c67dc6a915f9d8e8110b65514dcf52547e20b7b

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl tar clang-16 lld-16 gcc libc6-dev musl musl-dev musl-tools git file \
    && ln -sf /usr/bin/clang-16 /usr/local/bin/clang \
    && ln -sf /usr/bin/lld-16 /usr/local/bin/lld \
    && ln -sf /usr/bin/ld.lld-16 /usr/local/bin/ld.lld \
    && rm -rf /var/lib/apt/lists/*

ENV BLOOD_CC=/usr/bin/clang-16

RUN curl -fsSL "$BLOOD_URL" -o /tmp/blood.tar.gz \
    && echo "${BLOOD_SHA256}  /tmp/blood.tar.gz" | sha256sum -c - \
    && mkdir -p /opt/blood \
    && tar -xzf /tmp/blood.tar.gz -C /opt/blood \
    && rm /tmp/blood.tar.gz \
    && BLOOD_BIN="$(find /opt/blood -maxdepth 3 -type f -name blood | head -n 1)" \
    && test -n "$BLOOD_BIN" \
    && ln -s "$BLOOD_BIN" /usr/local/bin/blood \
    && blood --version

WORKDIR /src
COPY workspace.blood package.lock blood-lint.json ./
COPY pkg/core/package.blood ./pkg/core/package.blood
COPY pkg/server/package.blood ./pkg/server/package.blood
RUN blood pkg fetch
COPY migrations ./migrations
COPY pkg ./pkg

RUN mkdir -p /out \
    && blood build arbo.server.main -o /out/arbo --target x86_64-unknown-linux-musl --release --opt z --lto full \
    && strip /out/arbo \
    && ls -la /out/arbo \
    && file /out/arbo \
    && (ldd /out/arbo || true)

RUN mkdir -p \
        /rootfs/usr/local/bin \
        /rootfs/etc/ssl/certs \
        /rootfs/data \
        /rootfs/tmp \
    && cp /out/arbo /rootfs/usr/local/bin/arbo \
    && cp -L /etc/ssl/certs/ca-certificates.crt /rootfs/etc/ssl/certs/ca-certificates.crt \
    && printf 'arbo:x:65532:65532::/app:/sbin/nologin\n' > /rootfs/etc/passwd \
    && printf 'arbo:x:65532:\n' > /rootfs/etc/group \
    && printf 'hosts: files dns\n' > /rootfs/etc/nsswitch.conf \
    && chown 65532:65532 /rootfs/data \
    && chmod 0700 /rootfs/data \
    && chmod 1777 /rootfs/tmp

FROM scratch AS runtime
COPY --from=builder /rootfs /
COPY --from=web /src/web/dist /app/web/dist
COPY static /app/static
WORKDIR /app
USER 65532:65532
ENV ARBO_ENV=prod \
    ARBO_BIND=0.0.0.0:7466 \
    ARBO_DB_PATH=/data/arbo.db \
    ARBO_STATIC_DIR=/app \
    BLOOD_RT_NOCACHE=1
EXPOSE 7466
VOLUME ["/data"]
ENTRYPOINT ["/usr/local/bin/arbo"]
CMD ["serve"]
