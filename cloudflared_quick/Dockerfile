ARG BUILD_FROM
FROM $BUILD_FROM

ARG BUILD_ARCH
RUN set -euo pipefail \
  && apk add --no-cache curl jq ca-certificates python3 \
  && case "$BUILD_ARCH" in \
       aarch64) CARCH=arm64 ;; \
       amd64) CARCH=amd64 ;; \
       armv7) CARCH=arm ;; \
       armhf) CARCH=arm ;; \
       *) echo "Unsupported arch: $BUILD_ARCH" >&2; exit 1 ;; \
     esac \
  && curl -fsSL -o /usr/local/bin/cloudflared \
       "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${CARCH}" \
  && chmod +x /usr/local/bin/cloudflared \
  && cloudflared --version

COPY run.sh /
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
