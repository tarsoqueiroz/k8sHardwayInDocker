# MÓDULO 1: O Alicerce do Host e a Forja da Imagem Base

## Preparação do Host Hospedeiro (Podman)

O Podman opera de forma diferente do Docker: ele não utiliza um daemon central rodando como `root`. Por isso, precisamos ajustar algumas configurações no seu sistema operacional para permitir que containers simulem nós de infraestrutura com alta demanda de conexões e manipulação de arquivos.

### Passo 1: Instalação do Podman

Certifique-se de que o Podman está instalado na sua máquina física. No Debian/Ubuntu ou WSL2, execute:

```bash
sudo apt update
sudo apt install -y podman
```

### Passo 2: Ajuste de Limites do Sistema (Ajuste de Sysctl e Ulimits)

Nós Kubernetes gerenciam milhares de arquivos e conexões de rede simultaneamente. Precisamos aumentar os limites de instâncias de monitoramento de arquivos (inotify) no seu computador hospedeiro para evitar que o cluster trave sob carga.

Crie ou edite o arquivo /etc/sysctl.d/99-kubernetes-hardway.conf no seu host com o comando:

```bash
sudo bash -c 'cat <<EOF > /etc/sysctl.d/99-kubernetes-hardway.conf
fs.inotify.max_user_watches = 524288
fs.inotify.max_user_instances = 8192
EOF'

# Aplique as configurações imediatamente
sudo sysctl --system
```

## Engenharia da Imagem Base (A "Golden Image")

Criaremos um diretório para o projeto e criaremos um `Dockerfile` customizado. Esta imagem conterá o superconjunto de ferramentas: servirá tanto para o Control Plane quanto para os Workers.

### Passo 1: Criar a estrutura de diretórios

```bash
mkdir -p khd-lab/base-image
cd khd-lab/base-image
```

### Passo 2: O Dockerfile Estrutural (`Dockerfile`)

Crie o arquivo chamado `Dockerfile` dentro deste diretório. Este arquivo foi minuciosamente desenhado para:

- Instalar o `systemd` e limpar os serviços desnecessários de containers.
- Configurar o repositório oficial do Kubernetes e do Containerd.
- Instalar as ferramentas de rede essenciais que o Cilium exigirá mais tarde.

```Dockerfile
FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

# 1. Instalar Systemd e ferramentas essenciais de infraestrutura/rede
RUN apt-get update && apt-get install -y --no-install-recommends \
    systemd \
    systemd-sysv \
    conntrack \
    socat \
    iptables \
    iproute2 \
    ethtool \
    mount \
    ebtables \
    udev \
    kmod \
    curl \
    ca-certificates \
    gnupg \
    procps \
    crun \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# 2. Configurar o Systemd para ambiente de container
# Remove serviços desnecessários que tentariam acessar o hardware real
RUN cd /lib/systemd/system/sysinit.target.wants/; for i in *; do [ $i = systemd-tmpfiles-setup.service ] || rm -f $i; done; \
    rm -f /lib/systemd/system/multi-user.target.wants/*;\
    rm -f /etc/systemd/system/*.wants/*;\
    rm -f /lib/systemd/system/local-fs.target.wants/*; \
    rm -f /lib/systemd/system/sockets.target.wants/*udev*; \
    rm -f /lib/systemd/system/sockets.target.wants/*initctl*; \
    rm -f /lib/systemd/system/basic.target.wants/*;\
    rm -f /lib/systemd/system/anaconda.target.wants/*;

# 3. Adicionar repositório oficial do Kubernetes (Fixado na v1.31)
RUN mkdir -p -m 755 /etc/apt/keyrings && \
    curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.31/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes-archive-keyring.gpg && \
    echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.31/deb/ /' | tee /etc/apt/sources.list.d/kubernetes.list

# 4. Instalar Componentes do Kubernetes e o Containerd (CRI)
RUN apt-get update && apt-get install -y --no-install-recommends \
    containerd \
    kubelet \
    kubeadm \
    kubectl \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# 5. Configurar Containerd para usar Cgroups v2 (cgroupfs) e forçar o driver CRUN
#    e snapshotter native
#    Isso é crucial para bater com a configuração do Kubelet e do Host
RUN mkdir -p /etc/containerd && \
    containerd config default > /etc/containerd/config.toml && \
    sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml && \
    sed -i 's/snapshotter = "overlayfs"/snapshotter = "native"/g' /etc/containerd/config.toml

RUN mkdir -p /etc/containerd && \
    containerd config default > /etc/containerd/config.toml && \
    sed -i 's/SystemdCgroup = true/SystemdCgroup = false/g' /etc/containerd/config.toml && \
    sed -i 's/snapshotter = "overlayfs"/snapshotter = "native"/g' /etc/containerd/config.toml && \
    sed -i 's/runtime_type = "io.containerd.runc.v2"/runtime_type = "io.containerd.runc.v2"\n          runtime_path = "\/usr\/bin\/crun"/g' /etc/containerd/config.toml

# 6. Garantir que os serviços do containerd e kubelet iniciem via Systemd
RUN systemctl enable containerd.service

# Definimos que o container iniciará sempre executando o gerenciador do Systemd
CMD ["/lib/systemd/systemd"]
```

## Geração do Build da Imagem

Com o `Dockerfile` salvo, vamos compilar nossa imagem utilizando o Podman.

Execute o comando abaixo no terminal para iniciar o build:

```bash
podman build -t k8shwind-base:v1.31.0 .
```

**O que verificar após o término do Build?**

Execute o comando:

```bash
podman images
```

Você deverá ver a imagem listada com sucesso:

```bash
REPOSITORY               TAG         IMAGE ID      CREATED        SIZE
localhost/khd-node-base  v1.31.0     xxxxxxxxxxxx  Seconds ago    ~500 MB
```

## O que aprendemos neste módulo?

- **A anatomia de um Nó**: Entendemos que um nó Kubernetes precisa de um sistema operacional completo com suporte a serviços de background. Aprendemos a "limpar" o Systemd para que ele aceite rodar isolado dentro de um container.
- **Alinhamento de Cgroups**: Configuramos o `containerd` explicitamente para usar o driver de cgroup do Systemd (`SystemdCgroup = true`). Isso garante a conformidade bi-camada discutida no manifesto.

Com nossa imagem base forjada e pronta no repositório local do Podman, completamos com sucesso o Módulo 1.
