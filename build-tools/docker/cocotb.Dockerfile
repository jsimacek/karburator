FROM python:3.12-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      iverilog \
      make \
      gcc \
      g++ \
      libc6-dev \
 && rm -rf /var/lib/apt/lists/* \
 && pip install --no-cache-dir cocotb==2.1.0 pytest pyyaml

ENV HOME=/tmp
# Runtime user is always set to the invoking host user via --user "$(id -u):$(id -g)".
WORKDIR /workspace
