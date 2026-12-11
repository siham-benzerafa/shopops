#!/usr/bin/env bash
# ÉTAPE 7 — Test de charge sur le service ui pour déclencher l'HPA (2 -> 5 réplicas).
# Usage : ./ops/scripts/loadtest.sh start | stop
set -euo pipefail
case "${1:-}" in
  start)
    kubectl -n retail create deployment load --image=busybox:1.36 --replicas=4 -- \
      /bin/sh -c 'while true; do wget -q -O- http://ui/ >/dev/null 2>&1; done'
    echo "Observez :  kubectl -n retail get hpa ui -w     (dans un autre terminal : kubectl -n retail get pods -w)"
    ;;
  stop)
    kubectl -n retail delete deployment load --ignore-not-found
    ;;
  *) echo "Usage: $0 start|stop"; exit 1 ;;
esac
