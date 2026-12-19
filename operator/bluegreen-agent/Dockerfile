# Package index overrides for internal builds. `docker build .` without arguments is unchanged.
# Base images are resolved through the Docker daemon registry mirror and stay literal here.
#
#   docker build --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#                -t qubership-mistral-operator-bluegreen-agent .

FROM python:3.13.18-alpine3.24@sha256:9ef1a599f863231c3d91e941389bfdc4a2d6070557243d54df1a4e57015b960e

RUN apk upgrade --no-cache libcrypto3 libssl3 busybox busybox-binsh ssl_client sqlite-libs

ARG PIP_INDEX_URL=https://pypi.org/simple

WORKDIR /app

COPY requirements.txt .

RUN pip install --upgrade pip==26.2.2 && pip install -r requirements.txt

# RUN pip install --upgrade pip==23.3 "setuptools==70.0.0"

COPY . .

EXPOSE 8000

ENV DEBUG_LOG=false \
    HOST=0.0.0.0 \
    PG_USER='postgres' \
    PG_PASSWORD="" \
    PG_HOST='postgres' \
    PG_PORT='5432' \
    PG_DB_NAME='mistral'\
    TLS_ENABLED=false

USER 1005000:1005000
RUN find / -perm /6000 -type f -exec chmod a-s {} \; || true

CMD ["python3", "main.py"]
