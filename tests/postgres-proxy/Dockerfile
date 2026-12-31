FROM haproxy:3.5.0-alpine@sha256:e2f143f24f03c0139b94fb8a5bc833e8921c895baec9eb598b643924d51c2e68

ENV CONF_DIR=/usr/local/etc/haproxy/ \
    PROXY_PORT=5433 \
    POSTGRES_URL=localhost:5432

COPY conf "${CONF_DIR}"

CMD haproxy -d -f /usr/local/etc/haproxy/haproxy.cfg
