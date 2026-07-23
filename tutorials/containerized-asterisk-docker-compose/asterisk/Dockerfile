# =============================================================================
# Multi-stage Dockerfile for Asterisk 21 LTS
# Stage 1: Build Asterisk from source with selected modules
# Stage 2: Minimal runtime image with only what's needed
# =============================================================================

# -----------------------------------------------------------------------------
# Stage 1: Builder
# -----------------------------------------------------------------------------
FROM debian:bookworm-slim AS builder

ARG ASTERISK_VERSION=21.7.0
ARG OPUS_VERSION=1.5.2

# Avoid interactive prompts during build
ENV DEBIAN_FRONTEND=noninteractive

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    wget \
    git \
    pkg-config \
    autoconf \
    automake \
    libtool \
    # Asterisk core dependencies
    libjansson-dev \
    libxml2-dev \
    libncurses5-dev \
    libsqlite3-dev \
    uuid-dev \
    libssl-dev \
    # PJSIP dependencies
    libpjproject-dev \
    # Sound/codec dependencies
    libspeex-dev \
    libspeexdsp-dev \
    libopus-dev \
    libsndfile1-dev \
    libvorbis-dev \
    # Database/ODBC dependencies
    unixodbc-dev \
    libmariadb-dev \
    odbc-mariadb \
    # Lua for dialplan (optional)
    liblua5.4-dev \
    # HTTP/WebSocket dependencies (for ARI)
    libcurl4-openssl-dev \
    # SRTP for encrypted media
    libsrtp2-dev \
    # Editing/misc
    libedit-dev \
    libxslt1-dev \
    && rm -rf /var/lib/apt/lists/*

# Download and extract Asterisk source
WORKDIR /usr/src
RUN curl -fsSL "https://downloads.asterisk.org/pub/telephony/asterisk/asterisk-${ASTERISK_VERSION}.tar.gz" \
    -o asterisk.tar.gz \
    && tar xzf asterisk.tar.gz \
    && mv asterisk-${ASTERISK_VERSION} asterisk \
    && rm asterisk.tar.gz

WORKDIR /usr/src/asterisk

# Install MP3 source (for mp3 playback support)
RUN contrib/scripts/get_mp3_source.sh || true

# Configure Asterisk
# --with-pjproject-bundled downloads and builds pjproject matched to Asterisk version
# If system libpjproject is sufficient, use --with-pjproject instead
RUN ./configure \
    --prefix=/usr \
    --sysconfdir=/etc \
    --localstatedir=/var \
    --with-crypto \
    --with-ssl \
    --with-srtp \
    --with-pjproject-bundled \
    --with-jansson-bundled \
    --with-opus \
    --without-dahdi \
    --without-pri \
    --without-radius \
    --without-postgres \
    --without-sdl \
    --without-gtk2 \
    --without-x11

# Select modules to build using menuselect
# Enable: PJSIP, ARI, ConfBridge, Opus, Voicemail ODBC, CDR adaptive ODBC
# Disable: chan_sip (deprecated), DAHDI, unnecessary resource hogs
RUN make menuselect.makeopts \
    # ---- Enable essential modules ----
    && menuselect/menuselect \
        --enable res_pjsip \
        --enable res_pjsip_session \
        --enable res_pjsip_authenticator_digest \
        --enable res_pjsip_caller_id \
        --enable res_pjsip_endpoint_identifier_ip \
        --enable res_pjsip_endpoint_identifier_user \
        --enable res_pjsip_header_funcs \
        --enable res_pjsip_nat \
        --enable res_pjsip_outbound_authenticator_digest \
        --enable res_pjsip_outbound_registration \
        --enable res_pjsip_registrar \
        --enable res_pjsip_sdp_rtp \
        --enable res_pjsip_transport_websocket \
        --enable res_pjsip_dtmf_info \
        # ARI and HTTP
        --enable res_ari \
        --enable res_ari_channels \
        --enable res_ari_bridges \
        --enable res_ari_endpoints \
        --enable res_ari_recordings \
        --enable res_ari_playbacks \
        --enable res_ari_sounds \
        --enable res_ari_events \
        --enable res_http_websocket \
        --enable res_stasis \
        --enable res_stasis_answer \
        --enable res_stasis_playback \
        --enable res_stasis_recording \
        --enable res_stasis_snoop \
        # Conferencing (ConfBridge, no DAHDI needed)
        --enable app_confbridge \
        --enable app_audiosocket \
        # Codecs
        --enable codec_opus \
        --enable codec_speex \
        --enable codec_resample \
        # Database / CDR
        --enable cdr_adaptive_odbc \
        --enable cdr_csv \
        --enable func_odbc \
        --enable res_odbc \
        --enable res_odbc_transaction \
        # Voicemail with ODBC storage
        --enable app_voicemail_odbc \
        # Timing (timerfd works without DAHDI)
        --enable res_timing_timerfd \
        # Format support
        --enable format_mp3 \
        --enable format_wav \
        --enable format_wav_gsm \
        --enable format_sln \
        --enable format_ogg_vorbis \
        # ---- Disable what we don't need ----
        --disable chan_sip \
        --disable chan_dahdi \
        --disable chan_skinny \
        --disable chan_mgcp \
        --disable chan_unistim \
        --disable app_meetme \
        --disable res_timing_dahdi \
        --disable cdr_pgsql \
        --disable cel_pgsql \
        menuselect.makeopts

# Build Asterisk (use all available cores)
RUN make -j$(nproc)

# Install to staging directory
RUN make install DESTDIR=/tmp/asterisk-install \
    && make samples DESTDIR=/tmp/asterisk-install

# Download standard English sound files (GSM + WAV formats)
RUN make progdocs || true

# Download core sound packs to staging
RUN mkdir -p /tmp/asterisk-install/var/lib/asterisk/sounds/en \
    && cd /tmp/asterisk-install/var/lib/asterisk/sounds/en \
    && for pack in core extra; do \
         for fmt in gsm wav; do \
           curl -fsSL "https://downloads.asterisk.org/pub/telephony/sounds/asterisk-${pack}-sounds-en-${fmt}-current.tar.gz" \
           | tar xz 2>/dev/null || true; \
         done; \
       done

# Download MOH files
RUN mkdir -p /tmp/asterisk-install/var/lib/asterisk/moh \
    && cd /tmp/asterisk-install/var/lib/asterisk/moh \
    && curl -fsSL "https://downloads.asterisk.org/pub/telephony/sounds/asterisk-moh-opsound-wav-current.tar.gz" \
    | tar xz 2>/dev/null || true


# -----------------------------------------------------------------------------
# Stage 2: Runtime
# -----------------------------------------------------------------------------
FROM debian:bookworm-slim AS runtime

LABEL maintainer="your-email@example.com"
LABEL description="Asterisk 21 LTS - Production Container"
LABEL version="1.0"

ENV DEBIAN_FRONTEND=noninteractive

# Install only runtime dependencies (no compilers, no -dev packages)
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    # Core runtime libs
    libjansson4 \
    libxml2 \
    libncurses6 \
    libsqlite3-0 \
    libuuid1 \
    libssl3 \
    # Codec runtime libs
    libspeex1 \
    libspeexdsp1 \
    libopus0 \
    libsndfile1 \
    libvorbis0a \
    libvorbisenc2 \
    # Database/ODBC runtime
    unixodbc \
    libmariadb3 \
    odbc-mariadb \
    # SRTP
    libsrtp2-1 \
    # HTTP
    libcurl4 \
    # Editing
    libedit2 \
    # Lua runtime
    liblua5.4-0 \
    # envsubst for config templating
    gettext-base \
    # Useful debugging tools (remove in ultra-minimal builds)
    sngrep \
    tcpdump \
    net-tools \
    iputils-ping \
    dnsutils \
    procps \
    && rm -rf /var/lib/apt/lists/*

# Create asterisk user and group
RUN groupadd -r asterisk && useradd -r -g asterisk -s /bin/false asterisk

# Copy compiled Asterisk from builder stage
COPY --from=builder /tmp/asterisk-install/ /

# Create required directories with proper ownership
RUN mkdir -p \
    /var/run/asterisk \
    /var/log/asterisk \
    /var/log/asterisk/cdr-csv \
    /var/spool/asterisk/monitor \
    /var/spool/asterisk/voicemail \
    /var/spool/asterisk/tmp \
    /var/lib/asterisk \
    /etc/asterisk \
    && chown -R asterisk:asterisk \
    /var/run/asterisk \
    /var/log/asterisk \
    /var/spool/asterisk \
    /var/lib/asterisk \
    /etc/asterisk

# Copy entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Health check - verify Asterisk is responding
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD asterisk -rx "core show version" || exit 1

# Expose ports
# 5060: SIP UDP/TCP
# 5061: SIP TLS
# 8088: HTTP/ARI/WebSocket
# 8089: HTTPS/ARI/WebSocket
# 5038: AMI
# 10000-20000: RTP media
EXPOSE 5060/udp 5060/tcp 5061/tcp 8088/tcp 8089/tcp 5038/tcp
EXPOSE 10000-20000/udp

# Run as root initially (entrypoint drops privileges)
ENTRYPOINT ["/entrypoint.sh"]
CMD ["asterisk", "-fp"]
