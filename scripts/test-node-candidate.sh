#!/usr/bin/env bash
# Run only on a clean disposable GitHub runner. No production config or registry credentials.
set -euo pipefail
image=$1
bundle=$2
home=/opt/loom-node
[[ $EUID == 0 && ! -e $home && $image =~ ^loom-node-candidate:[0-9a-f]{40}$ ]]
mkdir -m 700 "$home"
mkdir "$home"/{deploy,bin}
cd "$home/deploy"
cp /bin/false ../bin/loom-node-manager
echo LOOM_MODE=easy > .env
docker tag "$image" ghcr.io/0800x/loom-node:local-fixture
cat > docker-compose.production.yml <<'YAML'
name: loom-upgrade-test
services:
  loom-node:
    image: ghcr.io/0800x/loom-node:local-fixture
    pull_policy: always
    env_file: .env
    healthcheck:
      test: ["CMD", "node", "-e", "fetch('http://127.0.0.1:7483/readyz').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]
      interval: 3s
      timeout: 4s
      retries: 10
    volumes:
      - fixture:/app/data
volumes:
  fixture:
YAML
compose=(docker compose --env-file "$PWD/.env" -f "$PWD/docker-compose.production.yml")
trap '"${compose[@]}" down' EXIT
cp docker-compose.production.yml original
"${compose[@]}" up -d --pull never --wait --wait-timeout 60
"${compose[@]}" exec -T loom-node touch /app/data/retained
bash "$bundle/node-candidate.sh" --check
bash "$bundle/node-candidate.sh" --install
cmp ../bin/loom-node-manager "$bundle/loom-node-manager"
bash "$bundle/node-candidate.sh" --install | grep -F 'Already installed and healthy'
"${compose[@]}" exec -T loom-node test -e /app/data/retained
grep -Fx "    image: $image" docker-compose.production.yml
# Exercise repeated upgrades from an existing preview, without replacing the rollback snapshot.
revision=$(cat "$bundle/revision.txt")
mv "$home/before-$revision" "$home/rollback-fixture"
bash "$bundle/node-candidate.sh" --check
mv "$home/rollback-fixture" "$home/before-$revision"
bash "$bundle/node-candidate.sh" --rollback
cmp docker-compose.production.yml original
cmp /bin/false ../bin/loom-node-manager
"${compose[@]}" exec -T loom-node test -e /app/data/retained
