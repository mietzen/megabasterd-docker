#!/usr/bin/env bash
# Smoke test: container starts, KasmVNC web UI answers on 5800, MB2 process runs.
set -xe

IMAGE="${DOCKER_USER}/megabasterd:${VERSION}-${ARCH}-${BUILD_NR}"

docker run -d --rm \
    --name megabasterd \
    --platform "${PLATFORM}" \
    -e WEB_PASSWORD=0123456789abcdef \
    -e KEYRING_PASSWORD=0123456789abcdef0123456789abcdef \
    -v megabasterd-test-config:/config \
    -v megabasterd-test-output:/output \
    "${IMAGE}"

# Wait for the app to come up
sleep 15

echo "== web UI answers on 5800 =="
docker exec megabasterd wget -q -O /dev/null http://localhost:5800/

echo "== megabasterd2 process running =="
docker exec megabasterd pgrep -f /opt/app/bin/megabasterd2

echo "== app binary present =="
docker exec megabasterd test -x /opt/app/bin/megabasterd2

echo "== logs =="
docker logs megabasterd | tail -20

docker container stop megabasterd
docker volume rm megabasterd-test-config megabasterd-test-output
