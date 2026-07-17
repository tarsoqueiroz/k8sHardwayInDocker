# MÓDULO 2: O Provisionamento da Infraestrutura de Rede

Neste módulo, o objetivo é criar uma rede isolada no Podman e subir as nossas "máquinas virtuais" (containers). Focaremos nas três premissas fundamentais do nosso manifesto:

- **Rede Lógica Isolada**: LAN simulada.
- **Isolamento via Cgroups v2**: limites de hardware para os workers.
- **Configuração de Borda**: o nó k8s-edge capturando as portas do host.

```txt
                      [ Máquina Host ]
                             │
            Portas: 80, 443, 6443, 8080, 8443
                             │
                             ▼
                        ┌──────────┐
                        │ k8s-edge │ (IP: 172.20.0.100)
                        └────┬─────┘
                             │
               Rede Podman (172.20.0.0/16)
                             │
     ┌───────────────────────┼───────────────────────┐
     ▼                       ▼                       ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│  k8s-master  │      │ k8s-worker-1 │      │ k8s-worker-2 │ ...
│ 172.20.0.10  │      │ 172.20.0.21  │      │ 172.20.0.22  │
└──────────────┘      └──────────────┘      └──────────────┘
```

## Criação da Rede Privada do Podman

Diferente do Docker, o Podman gerencia redes sem a necessidade de um daemon root persistente. Vamos criar uma rede chamada `khd-net` com a faixa de IPs `172.20.0.0/16`.

Execute no terminal do host:

```bash
podman network create \
  --subnet=172.20.0.0/16 \
  --gateway=172.20.0.1 \
  khd-net
```

## O Script de Inicialização dos Nós (`up.sh`)

Para não termos que rodar comandos gigantescos manualmente para cada nó, vamos automatizar a subida com um script em Bash. Este script configurará as montagens críticas de volumes (necessárias para que o `systemd` e o `containerd` operem), limites de hardware e privilégios.

Crie uma pasta para este módulo e crie o arquivo up.sh:

```bash
cd ..
mkdir -p modules/module-2
cd modules/module-2
touch up.sh
chmod +x up.sh
```

Abra o arquivo up.sh e cole o seguinte conteúdo:

```bash
#!/bin/bash

# Aborta o script se houver erros (exceto onde explicitamente tratado)
set -e

NETWORK="khd-net"
IMAGE="localhost/k8shwind-base:v1.31.0"

echo "=== 1. Limpando containers antigos se existirem ==="
# Removemos de forma forçada e jogamos eventuais erros de "não encontrado" para o limbo
podman rm -f k8s-edge     >/dev/null 2>&1 || true
podman rm -f k8s-master   >/dev/null 2>&1 || true
podman rm -f k8s-worker-1 >/dev/null 2>&1 || true
podman rm -f k8s-worker-2 >/dev/null 2>&1 || true
podman rm -f k8s-worker-3 >/dev/null 2>&1 || true

echo "=== 2. Criando volumes persistentes para o Control Plane ==="
# O '|| true' garante que o script não aborte se o volume já existir
podman volume create khd-etcd-data >/dev/null 2>&1 || true
podman volume create khd-k8s-certs >/dev/null 2>&1 || true

echo "=== 3. Subindo o nó EDGE (Gateway) ==="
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

echo "=== 4. Subindo o nó Control-Plane (k8s-master) ==="
podman run -d \
  --name k8s-master \
  --network $NETWORK \
  --ip 172.20.0.10 \
  --privileged \
  -v /lib/modules:/lib/modules:ro \
  -v khd-etcd-data:/var/lib/etcd \
  -v khd-k8s-certs:/etc/kubernetes \
  $IMAGE

echo "=== 5. Subindo os nós Workers (1, 2 e 3) com limites de hardware ==="
for i in 1 2 3; do
  podman run -d \
    --name k8s-worker-$i \
    --network $NETWORK \
    --ip 172.20.0.2$i \
    --privileged \
    --cpus=2.0 \
    --memory=2g \
    -v /lib/modules:/lib/modules:ro \
    $IMAGE
  echo "--> k8s-worker-$i criado (IP: 172.20.0.2$i | Limite: 2 CPU, 2GB RAM)"
done

echo "=== Infraestrutura de nós estabelecida com sucesso! ==="
podman ps
```

Execute o script para subir seu ambiente:

```bash
./up.sh
```

## Validação das Premissas do Módulo 2

Agora que as "máquinas virtuais" estão de pé, precisamos comprovar que o Systemd e o Containerd estão ativos e saudáveis internamente.

### Teste A: Verificar se o Systemd é o PID 1 no Nó Master

```bash
podman exec -it k8s-master ps -ef
```

**O que você deve ver**: O processo `/lib/systemd/systemd` rodando com o PID 1.

### Teste B: Verificar o status do Containerd (CRI) interno via Systemctl

Como o systemd está ativo, podemos usar os comandos normais de sistema:

```bash
podman exec -it k8s-master systemctl status containerd
```

**O que você deve ver**: O serviço ativo e rodando (`active (running)`).

### Teste C: Verificar se os limites de hardware estão aplicados no Worker

```bash
podman inspect k8s-worker-1 | grep -E "Memory|NanoCpus"
```

**O que você deve ver**: Valores de Memory em bytes compatíveis com 2GB e os NanoCpus compatíveis com 2 CPUs.

## O que aprendemos neste módulo?

- **Orquestração de Nós sem VM**: Vimos que o Podman é perfeitamente capaz de isolar serviços de rede em nível de infraestrutura, agindo como nosso provedor de hardware.
- **Isolamento de Cgroups Prático**: Ao limitar memória (`2g`) e CPU (`--cpus=2.0`), garantimos que o laboratório possa ser levado ao limite sob estresse, sem risco de corromper o sistema hospedeiro.
- **Mapeamento de Borda**: Garantimos que o tráfego do Host físico possui uma porta de entrada isolada (`k8s-edge`), simulando uma DMZ ou um Load Balancer de nuvem pública.

Com a infraestrutura de nós e rede estabilizada, finalizamos o Módulo 2 com sucesso!
