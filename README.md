# PROJETO K8sHinD: KUBERNETES HARDWAY In DOCKER

## Sobre o projeto

Esse projeto visa preencher a lacuna entre a "mágica" das ferramentas prontas como o `kind` e `minikube`, e o trabalho puramente manual em VMs, que muitas vezes é proibitivo em termos de recursos de hardware.

O projeto não foca apenas em "fazer funcionar", mas em entender o porquê de cada engrenagem. O uso do Cilium com substituição total do kube-proxy e um Edge Node dedicado eleva o nível técnico de um laboratório comum para uma simulação de topologia de datacenter real.

## Manifesto de Escopo e Arquitetura

- **Projeto**: KHD — Kubernetes Hard-Way in Docker

Documento de Referência de Engenharia de Sistemas (v2.1)

### Intenção e Filosofia do Projeto

O objetivo primário deste projeto é fornecer um **roteiro de documentação técnica e didática de engenharia de sistemas**, detalhando a construção, do absoluto zero, de um cluster Kubernetes estável, resiliente e escalável.

Para alcançar o entendimento profundado de cada engrenagem do ecossistema Cloud Native, rejeitamos o uso de instaladores automatizados "caixa-preta" (como o binário kind padrão, k3s ou minikube). Em vez disso, adotamos a filosofia do aclamado guia ***"Kubernetes: The Hard Way"*** de **Kelsey Hightower**, mas adaptada para uma infraestrutura moderna de **Containers Aninhados (Nested Containers)**.

Utilizaremos containers no sistema hospedeiro (Host) não como aplicações isoladas, mas simulando servidores limpos (*Bare Metal* ou *Virtual Machines*), onde controlaremos manualmente os runtimes, inicializadores de sistema, geração de certificados e topologias de rede.

### Pilares Tecnológicos (100% Opensource)

Para garantir total independência de licenciamento corporativo e aderência estrita aos padrões da **CNCF (Cloud Native Computing Foundation)**, a pilha tecnológica escolhida é composta por:

- **Motor de Virtualização do Host**: `Podman` – Operação sem daemon, focada em segurança e compatibilidade nativa com Cgroups v2 em modo **Rootless**.
- **Sistema Operacional dos Nós (Golden Image)**: `Rocky Linux 9` – Garante suporte nativo de fábrica a Cgroups v2 e ao ecossistema modular do Containerd/Crun em ambientes aninhados, oferecendo previsibilidade e estabilidade no gerenciamento do `systemd`.
- **Runtime de Container Interno (CRI)**: `Containerd` – O motor de execução padrão da indústria.
- **Runtime de Baixo Nível (OCI Engine)**: `crun` – Adotado de forma nativa pela flexibilidade e compatibilidade em ignorar falhas de permissão de gravação de OOM sob Namespaces de usuários comuns.
- **Orquestrador Base**: `Kubernetes` – Instalador via binários gerenciados pelo `kubeadm` para a governança de ciclo de vida.
- `Rede e Segurança (CNI)`: `Cilium` – Operando via **eBPF** nativo no Kernel para máxima performance e suporte avançado a `NetworkPolicies`.

### Arquitetura e Topologia do Ambiente

O ambiente laboratorial será composto por **5 containers iniciais**, isolados em uma sub-rede privada controlada, simulando a topologia de um datacenter corporativo de alta disponibilidade:

```
       [ Máquina Hospedeira / Host (Podman Rootless) ]
                            │
                  ┌─────────┴────────── (Mapeamento de Portas: 80, 443, 6443)
                  ▼
           ┌──────────────┐       
           │   k8s-edge   │ (Gateway / API Proxy: HAProxy ou Nginx)
           └──────┬───────┘
                  │ (Rede Privada Isolada: k8s-net)
     ┌────────────┼───────────────┬──────────────┐
     ▼            ▼               ▼              ▼
┌─────────┐ ┌────────────┐ ┌────────────┐ ┌────────────┐
│ control │ │ k8s-worker │ │ k8s-worker │ │ k8s-worker │
│ -plane1 │ │     -1     │ │     -2     │ │     -3     │
└─────────┘ └────────────┘ └────────────┘ └────────────┘
```

- `k8s-edge` **Nó Gateway/API Proxy**: Um container Linux puro na borda da infraestrutura. É o único nó com mapeamento direto de portas com o Host Hospedeiro (Portas 80, 443 e 6443). Balanceia as requisições utilizando **HAProxy/Nginx** com capacidade de evolução para **API Gateway** baseado em **Envoy**.
- `k8s-control-plane-1` **Nó Control Plane**: O cérebro do cluster. Executa o API Server, Controller Manager, Scheduler e o banco de dados `etcd`. Configurado com armazenamento persistente em volumes externos do Podman para resiliência e testes de atualização.
- `k8s-worker-1, k8s-worker-2 e k8s-worker-3` **Nós Workers**: Os músculos do cluster. Responsáveis por executar os Pods das aplicações e os agentes eBPF do Cilium.

### Diretrizes Técnicas Críticas

Para garantir estabilidade arquitetural e contornar restrições severas do Kernel Linux ao rodar contêineres aninhados em modo Rootless, o projeto adota os seguintes pilares de configuração:

#### O Sistema de Init Integrado (`systemd` como PID 1)

Nossa Golden Image Rocky Linux 9 executará o `systemd` como `PID 1` dentro dos containers. Isso garante compatibilidade total com o ciclo de vida do `kubelet` e do `containerd`, simulando o comportamento exato de um servidor de produção que gerencia dependências e reinicializações automáticas de serviços em background.

#### Isolamento de Recursos Bi-Camada (`Cgroups v2`)

- **Camada Host** ➡️ **Container-Nó**: O Podman limitará a CPU e a RAM de cada container Worker (ex: 2 Cores, 4GB de RAM).
- **Camada Container-Nó** ➡️ **Pods**: O `kubelet` gerenciará a partição interna de recursos das aplicações.

Esta abordagem protege a máquina hospedeira contra travamentos e permite simular cenários reais de estresse, como estrangulamento de CPU (*Throttling*) e expulsão de Pods por falta de memória (*Eviction*).

#### Ajuste Estrutural Nativo para Ambiente Rootless

A escolha do Rocky Linux 9 mitiga falhas de permissão através de diretivas limpas integradas ao ecossistema Red Hat:

- **Mapeamento de Cgroups via `crun`**: O `containerd` será configurado para apontar explicitamente para o runtime `/usr/bin/crun`. O `crun` trata graciosamente as restrições de escrita em `/proc/self/oom_score_adj` inerentes ao Rootless.
- **O Storage Driver `native`**: O `containerd` interno abandonará o driver `overlayfs` em favor do snapshotter `native`. Como o Kernel do host restringe montagens padrão de overlay dentro de Namespaces de usuários não privilegiados, a abordagem `native` garante a descompactação correta das imagens de sistema do Kubernetes.
- **Abstração de Logs do Kernel**: Os nós serão instanciados no Podman mapeando o barramento de mensagens do sistema através da flag `--device /dev/kmsg`, blindando o `kubelet` contra falhas de monitoramento.

#### Ciclo de Vida da Rede Dinâmica (Cilium Antecipado)

Para garantir automação nativa e escalabilidade, a CNI (Cilium) será instalada **imeditamente após a inicialização do nó Control Plane**. Dessa forma, o ecossistema de rede e segurança eBPF estará pronto na infraestrutura, permitindo que novos nós Workers recebam as configurações e entrem em estado `Ready` de forma 100% automatizada no momento em que executarem o comando de junção (`kubeadm join`).

### Capacidades Futuras Planejadas (Roteiro de Evolução)

O produto final desta documentação será robusto o suficiente para atuar como ambiente de testes de carga e simulações complexas do "Dia 2" de uma equipe de plataforma, incluindo:

- **Alta Disponibilidade (HA)**: Adição de novos nós de Control Plane e gerenciamento de Quórum do `etcd`.
- **Elasticidade Automática**: Testes de adição e exclusão graciosa de nós Workers (`cordon`, `drain` e `delete`).
- **Evolução Tecnológica**: Execução de atualizações manuais de versão do core do Kubernetes (Upgrades de subversões).
- **Segurança Avançada**: Aplicação e validação de regras restritivas de tráfego via `NetworkPolicies` processadas no Kernel por eBPF.

Este manifesto firma o compromisso técnico com o design do laboratório, servindo como guia de referência absoluto para todas as etapas práticas subsequentes.

## Roteiro de Engenharia

- **Fase 1: Fundação, Imagem e Hospedeiro**
  
  - **Passo 1**: Construção da Golden Image (Rocky Linux 9)
  
    **Descrição**: Escrita do Containerfile/Dockerfile focado em empacotar o `systemd` como PID 1, instalação do motor OCI (`crun`), runtime de alto nível (`containerd`), binários base do Kubernetes (`kubeadm`, `kubelet`, `kubectl`) e ferramentas de rede (`iproute`, `iptables`).

  - **Passo 2**: Preparação do Host (Podman Rootless)

    **Descrição**: Ajustes no sistema operacional hospedeiro, incluindo criação da rede isolada (`k8s-net`), liberações de sub-uids/sub-gids, e configurações de limites e parâmetros de kernel (`sysctl`) necessários para roteamento e eBPF.

- **Fase 2: Provisionamento da Infraestrutura Virtual**

  - **Passo 3**: Orquestração do Gateway de Borda (`k8s-edge`)

    **Descrição**: Instanciação do nó de borda com encaminhamento de portas do host e configuração do balanceador de carga (HAProxy/Nginx) para expor dinamicamente a API do Kubernetes (6443) e o tráfego de aplicação (80/443).

  - **Passo 4**: Inicialização dos Nós do Cluster (Control Plane & Workers)

    **Descrição**: Subida dos 4 containers restantes via Podman utilizando flags críticas para funcionamento do systemd aninhado, mapeamento do `/dev/kmsg`, isolamento de Cgroups v2 e montagem de volumes persistentes.

- **Fase 3: Bootstrap do Cluster e Redefinição de Rede (eBPF)**

  - **Passo 5**: Inicialização do Control Plane (`kubeadm init`)

    **Descrição**: Criação do arquivo de configuração do `kubeadm` para forçar o uso do `crun`, apontar para o endpoint do `k8s-edge` e, crucialmente, **pular a instalação do kube-proxy** (`skipPhases: addon/kube-proxy`).

  - **Passo 6**: Instalação do Cilium (Full Kube-Proxy Replacement)

    **Descrição**: Instalação imediata do Cilium via Helm/CLI logo após o control plane iniciar. Configuração do motor eBPF para assumir o roteamento nativo, balanceamento de serviços e políticas de rede antes da entrada dos workers.

- **Fase 4: Expansão, Validação e Operações de Dia 2**

  - **Passo 7**: Admissão Automatizada dos Nós Workers (`kubeadm join`)

    **Descrição**: Execução do comando de junção nos nós `k8s-worker-1, 2 e 3`, garantindo que os ajustes locais do containerd (driver `native`) e crun estejam operacionais para que os nós entrem direto em estado `Ready`.

  - **Passo 8**: Testes de Fumaça (Smoke Tests) e Validação de Arquitetura

    **Descrição**: Implantação de uma aplicação de teste para validar o balanceamento de carga do eBPF (Cilium), isolamento via `NetworkPolicies` e o roteamento de entrada pelo nó `k8s-edge`.

## Passo 1: Construção da Golden Image (Rocky Linux 9)




## Passo 2: Preparação do Host (Podman Rootless)




## Passo 3: Orquestração do Gateway de Borda (k8s-edge)




## Passo 4: Inicialização dos Nós do Cluster (Control Plane & Workers)




## Passo 5: Inicialização do Control Plane (kubeadm init)




## Passo 6: Instalação do Cilium (Full Kube-Proxy Replacement)




## Passo 7: Admissão Automatizada dos Nós Workers (kubeadm join)




## Passo 8: Testes de Fumaça (Smoke Tests) e Validação de Arquitetura




## That's all...

...folks!!!