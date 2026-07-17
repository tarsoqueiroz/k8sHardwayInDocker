#!/bin/bash

# Aborta o script se houver erros (exceto onde explicitamente tratado)
set -e

NETWORK="khd-net"
IMAGE="localhost/k8shwind-base:v1.31.0"

echo "=== 1. Garantindo a existência da rede do laboratório ==="
# Cria a rede khd-net se ela não existir, definindo a subrede correta
podman network inspect $NETWORK >/dev/null 2>&1 || \
  podman network create --subnet=172.20.0.0/16 $NETWORK

echo "=== 2. Limpando containers antigos se existirem ==="
# Removemos de forma forçada e jogamos eventuais erros de "não encontrado" para o limbo
podman rm -f k8s-edge     >/dev/null 2>&1 || true
podman rm -f k8s-master   >/dev/null 2>&1 || true
podman rm -f k8s-worker-1 >/dev/null 2>&1 || true
podman rm -f k8s-worker-2 >/dev/null 2>&1 || true
podman rm -f k8s-worker-3 >/dev/null 2>&1 || true

echo "=== 3. Criando volumes persistentes para o Control Plane ==="
podman volume create khd-etcd-data >/dev/null 2>&1 || true
podman volume create khd-k8s-certs >/dev/null 2>&1 || true

echo "=== 4. Subindo o nó EDGE (Gateway) ==="
podman run -d \
  --name k8s-edge \
  --network $NETWORK \
  --ip 172.20.0.100 \
  -p 80:80 \
  -p 443:443 \
  -p 6443:6443 \
  -p 8080:8080 \
  -p 8443:8443 \
  debian:bookworm-slim tail -f /dev/null

echo "=== 5. Subindo o nó Control-Plane (k8s-master) ==="
podman run -d \
  --name k8s-master \
  --network $NETWORK \
  --ip 172.20.0.10 \
  --privileged \
  --cgroupns=private \
  --security-opt label=disable \
  -v /sys/fs/cgroup:/sys/fs/cgroup:rw \
  -v /lib/modules:/lib/modules:ro \
  -v khd-etcd-data:/var/lib/etcd \
  -v khd-k8s-certs:/etc/kubernetes \
  $IMAGE

echo "=== 6. Subindo os nós Workers (1, 2 e 3) com limites de hardware ==="
for i in 1 2 3; do
  podman run -d \
    --name k8s-worker-$i \
    --network $NETWORK \
    --ip 172.20.0.2$i \
    --privileged \
    --cgroupns=private \
    --security-opt label=disable \
    --cpus=2.0 \
    --memory=2g \
    -v /sys/fs/cgroup:/sys/fs/cgroup:rw \
    -v /lib/modules:/lib/modules:ro \
    $IMAGE
  echo "--> k8s-worker-$i criado (IP: 172.20.0.2$i | Limite: 2 CPU, 2GB RAM)"
done

echo "=== Infraestrutura de nós estabelecida com sucesso! ==="
podman ps