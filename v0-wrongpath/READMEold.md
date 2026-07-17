# Kubernetes Hardway In Docker

## Sobre o projeto

Esse projeto visa preencher a lacuna entre a "mágica" das ferramentas prontas como o `kind` e `minikube`, e o trabalho puramente manual em VMs, que muitas vezes é proibitivo em termos de recursos de hardware.

O projeto não foca apenas em "fazer funcionar", mas em entender o porquê de cada engrenagem. O uso do Cilium com substituição total do kube-proxy e um Edge Node dedicado eleva o nível técnico de um laboratório comum para uma simulação de topologia de datacenter real.

## Manifesto

### 1. Intenção e Filosofia

A intenção deste projeto é desmistificar o processo das ferramentas de automação (como kind, k3d ou k3s), reconstruindo manualmente as camadas de um cluster Kubernetes. Utilizaremos o Docker apenas como um “hipervisor de processos”, isto é, como provedor de infraestrutura programável para simular nós físicos ou VMs.

O foco não é criar um ambiente de produção, mas sim um laboratório didático que exponha claramente a relação entre kernel do host, container runtime, kubelet, plano de controle, rede (CNI) e camada de exposição (Ingress).

### 2. Objetivos de Aprendizado e Entrega

- **Domínio de Imagens de Nó:** Construir um Dockerfile que prepare o ambiente de runtime (containerd), binários de rede e ferramentas de administração.
- **Bootstrapping Manual:** Executar o ciclo de vida do kubeadm (init/join) identificando falhas de pré-requisitos em tempo real.
- **Topologia Avançada:**
  - 1 Nó Control-plane.
  - 3 Nós Workers.
  - 1 Nó Edge/Gateway dedicado (Ingress/Proxy externo).
- **Persistência do `etcd`:** Volume específico para o etc (`/var/lib/etcd`) no Control-plane para manter o estado e possibilitar simular recuperação.
- **Rede e Segurança (eBPF):** Implementar o Cilium como CNI única, explorando a ausência do kube-proxy (Cilium em modo substituição total).
- **Observabilidade:** Instalação manual de Metrics Server e Dashboard para validar o fluxo de métricas entre os nós.
- **Comparação com Ferramentas Automatizadas:** Ao final, comparar a experiência de criar o cluster via KHD com a criação do mesmo tipo de topologia usando uma ferramenta como kind (ou similar), destacando o que é abstraído em cada etapa.
- **Documentação Didática:** Registrar cada fase em forma de tutoriais ou scripts reprodutíveis, priorizando a reprodutibilidade em qualquer host compatível.

### 3. Considerações Técnicas e Arquitetura

A. A Camada de "Hardware" (Docker Host)

Os nós serão containers rodando em uma rede Docker isolada (ex: 172.27.0.0/16). O container "Edge" terá mapeamento de portas estático com o Host para servir de ponto de entrada.

B. O Dockerfile Customizado (A Golden Image)

A imagem deve ser agnóstica à função (Control-plane ou Worker) baseada em uma distribuição Linux com systemd (ex.: `jrei/systemd-ubuntu`, Ubuntu 22.04), contendo:

- containerd configurado como runtime;
- kubeadm, kubelet, kubectl em versões alinhadas;
- ferramentas de rede (iproute2, iptables-nft, conntrack) e debugging (curl, jq, etc.).

O processo PID 1 dentro do container será o systemd, permitindo que o kubelet e demais serviços rodem como unidades gerenciadas.

Considerações:

- **Systemd/Init:** Necessário para gerenciar o ciclo de vida do kubelet dentro do container.
- **Cgroups v2:** Configuração necessária para que o Kubernetes gerencie recursos dentro de um ambiente já limitado pelo Docker.
- **Mounts Privilegiados:** Os containers precisarão de /lib/modules e /sys/fs/cgroup do host para que o Cilium/eBPF funcione.

C. Estratégia de Rede (Cilium + eBPF)

Diferente do Kind padrão, o foco será:

- **Direct Routing:** Sem encapsulamento se possível, para entender o roteamento IP puro.
- **Network Policies:** Testes práticos de isolamento de microserviços.

D. O Nó de Interface (Edge Node)

Este nó atuará como o "Load Balancer" do mundo real.

- **Função:** Rodar um Ingress Controller (Nginx ou HAProxy).
- **Portas:** Mapeará 80/443 do host para o cluster.

### 4. Roteiro de Execução (Milestones)

(Fase: Descrição / Resultado Esperado)

- **01 Blueprint:** Criação do Dockerfile e do docker-compose.yaml (ou script de subida). 5 containers "vazios" mas preparados rodando.
- **02 Gênese:** kubeadm init no Master e configuração do kubeconfig. API Server respondendo, mas nós NotReady.
- **03 Expansão:** kubeadm join dos 3 Workers e do Edge Node. Cluster com 5 nós visíveis no kubectl.
- **04 Conectividade:** Instalação do Cilium via Helm e validação de conectividade. Todos os nós em estado Ready.
- **05 Exposição:** Configuração do Ingress no Edge Node e Dashboard. Acesso ao Dashboard via navegador do Host.

### 5. Riscos e Mitigações Técnicas

- **Kernel do Host:** Como usaremos Cilium, o kernel do seu computador host (Linux/WSL2) deve suportar eBPF.
- **MTU:** Problemas comuns de rede em containers Docker que exigem ajuste de MTU nas interfaces virtuais.
- **Persistência:** Uso de volumes Docker para simular o armazenamento persistente dos nós (etcd).

## Pre-Req

Começando com o ambiente a ser utilizado.

