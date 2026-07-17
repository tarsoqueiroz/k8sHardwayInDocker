# PROJETO K8sHinD: KUBERNETES HARDWAY In DOCKER

## Sobre o projeto

Esse projeto visa preencher a lacuna entre a "mágica" das ferramentas prontas como o `kind` e `minikube`, e o trabalho puramente manual em VMs, que muitas vezes é proibitivo em termos de recursos de hardware.

O projeto não foca apenas em "fazer funcionar", mas em entender o porquê de cada engrenagem. O uso do Cilium com substituição total do kube-proxy e um Edge Node dedicado eleva o nível técnico de um laboratório comum para uma simulação de topologia de datacenter real.

## 00 - Manifesto

> [00-MANIFESTO.md](./00-MANIFESTO.md)

## Módulo 01: O Alicerce do Host e a Forja da Imagem Base

O objetivo deste módulo é preparar o terreno. Vamos configurar a máquina física e construir o "tijolo" fundamental do cluster: a imagem do nó.

**O que faremos**: Instalação e sintonia fina do Podman no host. Criação do Dockerfile da nossa Golden Image baseada em Debian Stable.

**Foco Técnico**: Habilitar o systemd para rodar como PID 1 dentro de um container e instalar o runtime interno containerd (CRI), além dos binários do Kubernetes (kubeadm, kubelet, kubectl).

> [01-MODULO-01.md](./01-MODULO-01.md)

## Módulo 02: O Provisionamento da Infraestrutura de Rede

Aqui, simularemos a criação do "Data Center" físico através de redes lógicas isoladas.

**O que faremos**: Criação da sub-rede privada no Podman. Inicialização e configuração dos 5 containers que servirão como nós, definindo limites rígidos de CPU e memória via Cgroups v2.

**Foco Técnico**: Configuração inicial do container k8s-edge, realizando o mapeamento estático das portas (80, 443, 6443, 8080, 8443) com a sua máquina real.

> [02-MODULO-02.md](./02-MODULO-02.md)

## Módulo 03: A Gênese do Control Plane e a Injeção da CNI

Neste estágio, daremos vida ao cérebro do cluster e resolveremos o principal gargalo de rede de forma antecipada.

**O que faremos**: Inicialização manual do primeiro nó mestre via kubeadm init, extração dos arquivos de configuração e certificados TLS internos.

**Foco Técnico**: Instalação imediata do Cilium operando via eBPF diretamente no Control Plane. Entendimento de como o cluster passa do estado NotReady para Ready antes mesmo dos workers existirem.

> [03-MODULO-03.md](./03-MODULO-03.md)

## Módulo 4: A Expansão do Cluster (O Join dos Workers)

Com o cérebro ativo e a rede pronta, daremos musculatura ao ambiente conectando as máquinas de carga.

**O que faremos**: Geração de tokens de autenticação no Control Plane e execução assistida do kubeadm join nos nós k8s-worker-1, 2 e 3.

**Foco Técnico**: Compreender o processo de TLS Bootstrapping (como o nó solicita e recebe certificados de segurança automaticamente) e observar o Cilium se propagando nativamente para os novos nós.

## Módulo 5: A Borda da Infraestrutura e Exposição de Serviços

O cluster estará operacional internamente, mas inacessível para o mundo de fora. Este módulo resolve a ponte de comunicação.

**O que faremos**: Configuração do HAProxy/Nginx dentro do container k8s-edge. Instalação de um Ingress Controller (como o NGINX Ingress) dentro do Kubernetes.

**Foco Técnico**: Mapear o fluxo completo do tráfego: sua máquina host ➡️ nó Edge ➡️ Ingress Controller ➡️ Pod da Aplicação.

## Módulo 6: Observabilidade, Carga e Operações do "Dia 2"

O grand finale. Transformamos o laboratório didático em um ambiente de simulação e estresse de alta fidelidade.

**O que faremos**: Instalação do Metrics Server e do Kubernetes Dashboard (usando as portas 8080/8443). Execução de um teste de carga agressivo para forçar cenários de infraestrutura.

**Foco Técnico**: Visualizar na prática o comportamento de CPU Throttling e Pod Eviction controlados pelo Cgroups v2 que configuramos no Módulo 2.
