# Builds maint with the pinned Blood compiler, then copies the binary into a small image.
FROM debian:trixie-slim AS source
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates clang curl git lld
ARG BLOOD_VERSION=0.0.25
RUN curl -fsSL --proto '=https' -o /tmp/install.sh "https://raw.githubusercontent.com/anomalyco/blood/v${BLOOD_VERSION}/tools/install/install.sh" \
  && sh /tmp/install.sh --version "$BLOOD_VERSION"
ENV PATH="/root/.blood/bin:${PATH}"
WORKDIR /src
COPY package.blood package.lock ./
COPY *.blood ./
# Runs on any 64-bit CPU of the architecture, not only ones like the build machine's.
ENV BLOOD_CPU=generic
RUN blood pkg fetch

# These stages run side by side. The final image takes a file from each, so a failing test stops
# the build. The cases for the real model need oMLX, so they don't run here.
FROM source AS test
RUN blood test --skip-tag model && touch /tested

FROM source AS build
RUN mkdir -p bin && blood build maint.main -o bin/maint

FROM debian:trixie-slim AS scanner
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl
ARG OSV_VERSION=2.8.1
ARG OSV_SHA256_ARM64=883a9bd165b837e92a745ec87d7a307d663420009f553d1a78415a399a7d63fc
ARG OSV_SHA256_AMD64=57f5f728d1d2e5fe74c38e9e900d3ce707316b206360cfc3a798eb997d183b1f
RUN arch="$(dpkg --print-architecture)" \
  && case "$arch" in arm64) sum="$OSV_SHA256_ARM64" ;; amd64) sum="$OSV_SHA256_AMD64" ;; *) echo "no osv-scanner for $arch" >&2; exit 1 ;; esac \
  && curl -fsSL --proto '=https' -o /osv-scanner "https://github.com/google/osv-scanner/releases/download/v${OSV_VERSION}/osv-scanner_linux_${arch}" \
  && echo "$sum  /osv-scanner" | sha256sum -c - \
  && chmod 755 /osv-scanner

FROM debian:trixie-slim
# maint runs curl for every request and git to copy projects, and needs the time zones to know
# when it is night.
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git tzdata \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --uid 1000 --no-create-home --shell /usr/sbin/nologin maint \
  && install -d -o maint -g maint /data
COPY --from=scanner /osv-scanner /usr/local/bin/osv-scanner
COPY --from=build /src/bin/maint /usr/local/bin/maint
COPY --from=test /tested /usr/local/share/maint-tested
ENV MAINT_DB=/data/maint.db MAINT_SECRETS=/secrets MAINT_LISTEN=0.0.0.0 MAINT_PORT=7879 HOME=/tmp
USER maint
VOLUME /data
EXPOSE 7879
STOPSIGNAL SIGTERM
ENTRYPOINT ["maint"]
CMD ["serve"]
