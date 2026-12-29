#!/bin/bash

# Source common environment variables  
source ../../00_common_env.sh  

# Objective:  
# The base image must carry the Docker CLI + compose plugin (client-only,
# baked at build time by scripts/install_docker_cli.sh) so the dev container
# can drive the HOST docker daemon through the mounted /var/run/docker.sock
# (docker-out-of-docker). Neither check needs a running daemon.

echo -e "\n=== Verifying docker CLI + compose plugin in ${IMAGE_NAME_SUFFIX_BASE_SOFTWARE}:${IMAGE_VERSION} ==="  

OUTPUT=$(docker run --rm --entrypoint bash "${IMAGE_NAME_SUFFIX_BASE_SOFTWARE}:${IMAGE_VERSION}" -c 'docker --version && docker compose version' 2>&1) && RC=0 || RC=$?

if [ "$RC" -eq 0 ]; then  
    echo "$OUTPUT"  
    echo "✅ OK: Docker CLI + compose plugin are baked into the image."  
else  
    echo "❌ ERROR: docker CLI / compose plugin missing or broken in the image:"  
    echo "$OUTPUT"  
    exit 1  
fi