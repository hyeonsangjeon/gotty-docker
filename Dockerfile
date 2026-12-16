FROM ubuntu:26.04

ARG GOTTY_VERSION=v1.11.0
ARG TARGETARCH

LABEL maintainer="hyeonsangjeon" \
      org.opencontainers.image.title="gotty-docker" \
      org.opencontainers.image.description="A browser terminal with a read-only monitor, authenticated Bash and shared tmux." \
      org.opencontainers.image.source="https://github.com/hyeonsangjeon/gotty-docker" \
      org.opencontainers.image.licenses="MIT"

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    GOTTY_ADDRESS=0.0.0.0 \
    GOTTY_PORT=8080 \
    GOTTY_RECONNECT=true \
    SHELL=/bin/bash

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN set -eux; \
    export DEBIAN_FRONTEND=noninteractive; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        curl \
        less \
        nano \
        procps \
        sudo \
        tmux; \
    rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    case "${TARGETARCH:-amd64}" in \
        amd64) gotty_arch="amd64" ;; \
        arm64) gotty_arch="arm64" ;; \
        arm) gotty_arch="arm" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    asset="gotty_${GOTTY_VERSION}_linux_${gotty_arch}.tar.gz"; \
    base_url="https://github.com/sorenisanerd/gotty/releases/download/${GOTTY_VERSION}"; \
    curl --retry 3 -fsSLO "${base_url}/SHA256SUMS"; \
    curl --retry 3 -fsSLO "${base_url}/${asset}"; \
    awk -v file="${asset}" '$2 == file' SHA256SUMS | sha256sum -c -; \
    curl --retry 3 -fsSL --create-dirs -o /usr/local/share/doc/gotty/LICENSE "${base_url}/LICENSE"; \
    tar -xzf "${asset}" -C /usr/local/bin ./gotty; \
    chmod 0755 /usr/local/bin/gotty; \
    rm -f "${asset}" SHA256SUMS

# GoTTY's index template exposes the title but not the server's write policy.
COPY web/index.html /usr/local/share/gotty/read-only.html
RUN sed 's/data-write="false"/data-write="true"/' /usr/local/share/gotty/read-only.html \
      > /usr/local/share/gotty/interactive.html && \
    grep -q 'data-write="true"' /usr/local/share/gotty/interactive.html

COPY LICENSE /usr/local/share/doc/gotty-docker/LICENSE
COPY --chmod=0755 scripts/monitor.sh /usr/local/bin/gotty-monitor
COPY --chmod=0755 scripts/healthcheck.sh /usr/local/bin/gotty-healthcheck
COPY --chmod=0755 run_gotty.sh /usr/local/bin/run_gotty.sh

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["/usr/local/bin/gotty-healthcheck"]

CMD ["/usr/local/bin/run_gotty.sh"]
