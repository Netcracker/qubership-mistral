# Package index overrides for internal builds. `docker build .` without arguments is unchanged.
# Base images are resolved through the Docker daemon registry mirror and stay literal here.
#
#   docker build --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#                -t qubership-mistral-operator-bluegreen-agent .

# Python 3.11: uvicorn 0.55.0 and later require Python >=3.11.
FROM python:3.11-alpine3.24@sha256:7fbad8e4652eae0186429a6f26cf5b23e27e8c6fd7ac4d0cfd7a6988cdeea1e1

ARG PIP_INDEX_URL=https://pypi.org/simple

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
