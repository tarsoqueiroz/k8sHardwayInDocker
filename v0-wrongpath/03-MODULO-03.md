# MÓDULO 3: A Gênese do Control Plane e a Injeção da CNI

Neste módulo, daremos vida ao cérebro do cluster Kubernetes e resolveremos o principal elemento de rede: a instalação imediata do Cilium via eBPF.

```txt
                ┌────────────────────────────────────┐
                │        k8s-master Container        │
                │                                    │
                │  ┌───────────────┐                 │
                │  │ kubeadm init  │                 │
                │  └──────┬────────┘                 │
                │         ▼                          │
                │  ┌───────────────┐                 │
                │  │ Control Plane │ (Certificados e │
                │  │   NotReady    │  manifestos)    │
                │  └──────┬────────┘                 │
                │         ▼                          │
                │  ┌───────────────┐                 │
                │  │  Instala CNI  │                 │
                │  │   (Cilium)    │                 │
                │  └──────┬────────┘                 │
                │         ▼                          │
                │  ┌───────────────┐                 │
                │  │ Control Plane │                 │
                │  │     Ready     │                 │
                │  └───────────────┘                 │
                └────────────────────────────────────┘
```

## O Planejamento do Kubeadm

Por padrão, o `kubeadm` tentará configurar o cluster usando configurações genéricas. Como estamos rodando em uma infraestrutura simulada por containers, precisamos passar parâmetros cirúrgicos para ele:

- `--apiserver-advertise-address=172.20.0.10`: O IP do nosso container Master na rede do Podman.
- `--pod-network-cidr=10.244.0.0/16`: O bloco de IPs privados que o Cilium usará para atribuir aos Pods.
- `--control-plane-endpoint=172.20.0.10:6443`: Ponto de entrada da API (nesta fase, aponta para o próprio Master, mas no Módulo 5 mudaremos no Edge para criar Alta Disponibilidade).

## Inicializando o Control Plane

Acesse o terminal interno do container `k8s-master` para executar o bootstrap do Kubernetes.

### Passo 1: Entrar no container Master

```bash
podman exec -it k8s-master bash
```

### Passo 2: Executar o Kubeadm Init

Execute o comando abaixo para iniciar o cluster. O parâmetro `--skip-phases=addon/kube-proxy` é crucial, pois faremos com que o **Cilium substitua o kube-proxy por completo utilizando eBPF nativo**:

```bash
kubeadm init \
  --apiserver-advertise-address=172.20.0.10 \
  --pod-network-cidr=10.244.0.0/16 \
  --control-plane-endpoint=172.20.0.10:6443 \
  --skip-phases=addon/kube-proxy \
  --ignore-preflight-errors=SystemVerification
```

*O processo deve levar entre 30 a 60 segundos. O `kubeadm` gerará os certificados de autoridade (CA), subirá o `etcd` e iniciará os componentes de controle.*

### Passo 3: Configurar o acesso ao kubectl (Ainda dentro do Master)

Para que o usuário root do container master possa utilizar o kubectl, configure as credenciais:

Bash
mkdir -p $HOME/.kube
cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
chown $(id -u):$(id -g) $HOME/.kube/config
Passo 3.4: Validar o Estado de Limbo
Execute o comando abaixo para checar o status do nó Control Plane:

Bash
kubectl get nodes
O que você deve ver: O nó k8s-master listado, mas com o status NotReady.

O porquê: Não há CNI instalada no cluster para configurar a interface de rede de loopback dos pods.

3. A Injeção da CNI Cilium
Agora, faremos a instalação do Cilium diretamente no Control Plane utilizando o repositório oficial do Helm.

Passo 3.5: Instalar o Helm dentro do Container Master
Ainda dentro do console do k8s-master, execute os comandos abaixo para baixar e instalar o gerenciador de pacotes Helm:

Bash
curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
chmod 700 get_helm.sh
./get_helm.sh
Passo 3.6: Adicionar o repositório do Cilium e fazer o Deploy
Vamos configurar o Cilium para rodar em modo de substituição total do kube-proxy (kubeProxyReplacement=true). Isso garante que todo o roteamento seja manipulado por código eBPF compilado dinamicamente no Kernel do host:

Bash
helm repo add cilium https://helm.cilium.io/
helm repo update

helm install cilium cilium/cilium --version 1.15.5 \
  --namespace kube-system \
  --set kubeProxyReplacement=true \
  --set k8sServiceHost=172.20.0.10 \
  --set k8sServicePort=6443
4. Validação da Gênese do Cluster
Aguarde cerca de 30 segundos para que os pods do Cilium e o CoreDNS inicializem e execute a validação:

Teste A: Verificação do nó Master
Bash
kubectl get nodes
O que você deve ver: O nó k8s-master mudando magicamente o status de NotReady para Ready!

Teste B: Verificação dos Pods do Sistema
Bash
kubectl get pods -n kube-system
O que você deve ver: Todos os pods (coredns, etcd, kube-apiserver, cilium-operator, cilium) com o status Running.

Uma vez validados os testes, você pode sair do container do Master:

Bash
exit
🧠 O que aprendemos neste módulo?
Bootstrapping com Kubeadm: Compreendemos como parametrizar o instalador oficial do Kubernetes para amarrar os endereços IP da rede privada criada no Podman.

O Poder do eBPF (Sem Kube-proxy): Forçamos a dispensa do tradicional (e lento) componente kube-proxy, deixando a cargo do Cilium e de suas tabelas de eBPF injetadas no kernel o roteamento do cluster.

Instalação Antecipada: Ao instalar o Cilium logo após o Control Plane, garantimos que a rede já está ativa na API, permitindo que a adição de futuros Workers seja automatizada.

Se o seu kubeadm init finalizar com sucesso e o nó Master estiver como Ready, completamos o Módulo 3!
