# Linux preview upgrade

For an existing healthy production Node in /opt/loom-node with Docker Compose v2 and the original local images. Use the Actions upgrade archive matching the server CPU, check the archive digest against authenticated Actions metadata and unpack in a root-only directory. Close Manager and make a verified backup of data and configuration first.

Run `sudo bash node-candidate.sh --check` then `sudo bash node-candidate.sh --install` during a maintenance window. This replaces the Manager and the Node service image, briefly interrupting connections. It leaves .env, data volumes, MinIO, storage initialization, and the published channel record alone. Check readiness and message delivery. To revert the service and Manager, use `sudo bash node-candidate.sh --rollback` from the same directory. This does not restore database contents. Keep the old image locally. A subsequent official installation can replace the preview image.
