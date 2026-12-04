# Pip index overrides for internal builds. The defaults are the public
# upstreams, so `docker build .` without arguments is unchanged. Base images are
# resolved through the Docker daemon registry mirror and stay literal here.
#
# Internal build example:
#   docker build \
#     --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#     --build-arg PIP_TRUSTED_HOST=<mirror-host> \
#     -t qubership-mistral-operator-bluegreen-agent .
ARG PIP_INDEX_URL=https://pypi.org/simple
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

FROM python:3.15.2-alpine3.24@sha256:0f9552bb28711333da16915ec146f5e6bb44a7fdac9ced15dc17c2e0206346dd

ARG PIP_INDEX_URL
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

ENV PIP_INDEX_URL=${PIP_INDEX_URL} \
    PIP_EXTRA_INDEX_URL=${PIP_EXTRA_INDEX_URL} \
    PIP_TRUSTED_HOST=${PIP_TRUSTED_HOST}

WORKDIR /app

COPY requirements.txt .

RUN pip install --upgrade pip==25.3 && pip install -r requirements.txt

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
