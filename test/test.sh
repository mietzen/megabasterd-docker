#!/usr/bin/env bash
# Smoke test: container starts, noVNC web UI answers on 5800, MB2 process runs,
# verified via InSpec against the running container.
set -xe

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

IMAGE="${DOCKER_USER}/megabasterd:${VERSION}-${ARCH}-${BUILD_NR}"

cleanup() {
  docker container stop megabasterd >/dev/null 2>&1 || true
  docker container rm -f megabasterd >/dev/null 2>&1 || true
  docker volume rm megabasterd-test-config megabasterd-test-output >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "Setup"
# no --rm: if the app crashes, the container must stay around so the failure
# path below can dump its logs (trap cleanup removes it either way)
docker run -d \
    --name megabasterd \
    --platform "${PLATFORM}" \
    -v megabasterd-test-config:/config \
    -v megabasterd-test-output:/output \
    "${IMAGE}"

# Tools needed by the InSpec controls (ubuntu base: apt, not apk)
docker exec -u 0 megabasterd apt-get update -qq
docker exec -u 0 megabasterd apt-get install -y -qq net-tools procps >/dev/null

# Wait for the app to come up (jlesage init is heavy: nginx, fontconfig, Xvnc;
# under QEMU emulation on the arm64 runner this can take several minutes)
ready=0
for i in $(seq 1 60); do
  if docker exec megabasterd wget -q -O /dev/null http://localhost:5800/ 2>/dev/null \
     && docker exec megabasterd pgrep -f /opt/app/bin/megabasterd2 >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 5
done
if [ "$ready" != "1" ]; then
  echo "ERROR: container did not come up in time; logs follow"
  docker logs megabasterd 2>&1 | tail -40 || true
  exit 1
fi

echo "Test"
inspec exec "${SCRIPT_DIR}/integration" -t docker://megabasterd

echo "Logs"
docker logs megabasterd | tail -20
