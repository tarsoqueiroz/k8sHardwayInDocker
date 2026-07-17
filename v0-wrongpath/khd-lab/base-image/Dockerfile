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
