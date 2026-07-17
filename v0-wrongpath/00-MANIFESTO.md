# MANIFESTO DE ESCOPO E ARQUITETURA

Projeto: KHD — Kubernetes Hard-Way in Docker

## INTENÇÃO E FILOSOFIA DO PROJETO

O objetivo primário deste projeto é fornecer um **roteiro de documentação técnica e didática de engenharia de sistemas**, detalhando a construção, do absoluto zero, de um cluster Kubernetes estável, resiliente e escalável.

Para alcançar o entendimento profundo de cada engrenagem do ecossistema Cloud Native, rejeitamos o uso de instaladores automatizados "caixa-preta" (como o binário `kind` padrão, `k3s` ou `minikube`). Em vez disso, adotamos a filosofia do aclamado guia ***"Kubernetes: The Hard Way"*** de **Kelsey Hightower**, mas adaptada para uma infraestrutura moderna de **Containers Aninhados (Nested Containers)**.

Utilizaremos containers no sistema hospedeiro (Host) não como aplicações isoladas, mas simulando servidores limpos (*Bare Metal* ou *Virtual Machines*), onde controlaremos manualmente os runtimes, inicializadores de sistema, geração de certificados e topologias de rede.

## PILARES TECNOLÓGICOS (100% OPEN-SOURCE)

Para garantir total independência de licenciamento corporativo e aderência estrita aos padrões da **CNCF (Cloud Native Computing Foundation)**, a pilha tecnológica escolhida para este ambiente é composta por:

- **Motor de Virtualização do Host**: `Podman` - Operação sem daemon, focada em segurança e compatibilidade nativa com Cgroups v2.
- **Sistema Operacional dos Nós (Golden Image)**: `Debian Stable` - Garante uma pegada leve de disco/memória, previsibilidade e estabilidade no gerenciamento do systemd.
- **Runtime de Container Interno (CRI)**: `Containerd` - O motor de execução padrão da indústria.
- **Orquestrador base:** `Kubernetes` - Instalador via binários gerenciados pelo `kubeadm` para a governança de ciclo de vida.
- **Rede e Segurança (CNI)**: `Cilium` - Operando via **eBPF** nativo no Kernel para máxima performance e suporte avançado a `NetworkPolicies`.

## ARQUITETURA E TOPOLOGIA DO AMBIENTE

O ambiente laboratorial será composto por **5 containers iniciais**, isolados em uma sub-rede privada controlada, simulando a topologia de um datacenter corporativo de alta disponibilidade:

**Componentes do Cluster**:

- **`k8s-edge` Nó Gateway/API Proxy**: Um container Linux puro (Debian) que atua na borda da infraestrutura.
  - Único nó com mapeamento direto de portas com o Host Hospedeiro (Portas 80, 443 e 6443).
  - Responsável por receber requisições externas e balanceá-las entre os nós internos do cluster utilizando inicialmente **HAProxy/Nginx** com capacidade de evolução para API Gateway baseado em Envoy.
- **`k8s-control-plane-1` Nó Control Plane**: O cérebro do cluster.
  - Executa o API Server, Controller Manager, Scheduler e o banco de dados etcd.
  - Configurado com armazenamento persistente externado em volumes do Podman para garantir resiliência e possibilitar futuros testes de atualização.
- **`k8s-worker-1`, `k8s-worker-2` e `k8s-worker-3` (Nós Workers)**: Os músculos do cluster.
  - Responsáveis por receber e executar as cargas de trabalho (Pods) dos usuários, além de rodar os agentes do Cilium.

## DIRETRIZES TÉCNICAS CRÍTICAS

A conformidade e o sucesso didático deste ambiente dependem do cumprimento de três premissas arquiteturais discutidas e acordadas:

**A. O Sistema de Init Integrado (`systemd`)**

Nossa *Golden Image* Debian será forçada a executar o `systemd` como `PID 1` dentro dos containers. Isso garante compatibilidade total com o ciclo de vida do `kubelet` e do `containerd`, simulando o comportamento exato de um sistema operacional de produção que gerencia dependências e reinicializações automáticas de serviços em background.

**B. Isolamento de Recursos Bi-Camada (`Cgroups v2`)**

O ambiente será configurado em duas camadas de isolamento de hardware:

- **Camada Host ➡️ Container-Nó**: O Podman limitará a CPU e a RAM de cada container Worker (ex: 2 Cores, 4GB de RAM).
- **Camada Container-Nó ➡️ Pods**: O `kubelet` gerenciará a partição interna de recursos das aplicações.

Esta abordagem protege a máquina hospedeira contra travamentos e permite simular com fidelidade cenários reais de estresse, como estrangulamento de CPU (Throttling) e expulsão de Pods por falta de memória (Eviction).

**C. Ciclo de Vida da Rede Dinâmica (Cilium Antecipado)**

Para garantir automação nativa e escalabilidade, a CNI (Cilium) será instalada **imediatamente após a inicialização do nó Control Plane**. Dessa forma, o ecossistema de rede e segurança eBPF estará pronto na infraestrutura, permitindo que novos nós Workers (atuais ou futuros) recebam as configurações e entrem em estado `Ready` de forma 100% automatizada no momento em que executarem o comando de junção (`kubeadm join`).

## CAPACIDADES FUTURAS PLANEJADAS (ROTEIRO DE EVOLUÇÃO)

Embora concebido como uma ferramenta de aprendizado, o produto final desta documentação será robusto o suficiente para atuar como ambiente de testes de carga e simulações complexas do "Dia 2" de uma equipe de plataforma, incluindo:

- **Alta Disponibilidade (HA)**: Adição de novos nós de Control Plane e gerenciamento de Quórum do `etcd`.
- **Elasticidade Automática**: Testes de adição e exclusão graciosa de nós Workers (`cordon`, `drain` e `delete`).
- **Evolução Tecnológica**: Execução de atualizações manuais de versão do core do Kubernetes (Upgrades de subversões).
- **Segurança Avançada**: Aplicação e validação de regras restritivas de tráfego via `NetworkPolicies` processadas no Kernel por eBPF.

Este manifesto firma o compromisso técnico com o design do laboratório, servindo como guia de referência para todas as etapas práticas subsequentes.
