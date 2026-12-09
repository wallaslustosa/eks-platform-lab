# EKS Platform Lab

Provisionamento **padronizado e automatizado** de clusters Amazon EKS com Terraform e Terragrunt: rede, cluster, IRSA por addon, Karpenter, AWS Load Balancer Controller, Istio, Argo CD e monitoramento, com pipeline self-service no GitHub Actions (OIDC) e integração com Backstage.

> Laboratório de estudo e portfólio. Tudo foi escrito do zero, com foco em entender cada peça.

## Arquitetura

```mermaid
flowchart TB
  subgraph GH[GitHub]
    PR[Pull Request] --> CI[ci.yml<br/>fmt + validate]
    BS[Backstage template] --> CL[cluster.yml<br/>plan / apply / destroy]
  end
  CL -- OIDC, sem access key --> AWS
  subgraph AWS[Conta AWS - us-east-1]
    subgraph VPC[VPC 10.0.0.0/16 - 3 AZs]
      PUB[Subnets públicas /24<br/>ALB + NAT]
      PRIV[Subnets privadas /20<br/>nodes e pods]
    end
    EKS[EKS control plane<br/>Access Entries + OIDC]
    SYS[Node group system<br/>Karpenter, ALB Ctrl, Argo, Istio]
    KN[Nodes do Karpenter<br/>NodePools general e heavy<br/>spot + on-demand, amd64 + arm64]
    SQS[SQS + EventBridge<br/>interrupções spot]
  end
  EKS --- SYS
  SYS -- Karpenter cria --> KN
  SQS --> SYS
  ARGO[Argo CD] -- sincroniza gitops/ --> KN
```

## Estrutura

```
bootstrap/          # roda 1x: bucket de state, budget, role OIDC do GitHub
modules/            # módulos Terraform reutilizáveis
  network/          # VPC escrita na mão (subnets, NAT, rotas, endpoint S3)
  irsa/             # 1 role IAM por ServiceAccount
  eks/              # cluster, access entries, addons com IRSA, node group system
  karpenter/        # IAM, fila de interrupção, Helm, NodePools (chart local)
  alb-controller/   # policy oficial + IRSA + Helm
  platform/         # Istio, Argo CD, kube-prometheus-stack
live/
  root.hcl          # backend S3 + provider + tags (DRY)
  lab/
    env.hcl         # tudo que muda por ambiente, incluindo VERSÕES
    network/ eks/ karpenter/ alb-controller/ platform/
values/             # values Helm usados no kind E na AWS
local/              # cluster kind para praticar de graça
gitops/             # App of Apps do Argo CD + app demo com Ingress ALB
examples/           # testes de Karpenter e IRSA
scripts/destroy.sh  # destroy na ordem certa
backstage/          # template de self-service
```

## Ordem de dependência

`network → eks → karpenter + alb-controller → platform`

O Terragrunt lê os blocos `dependency` e aplica nessa ordem com `terragrunt run --all apply`.

## Pré-requisitos

- Conta AWS própria com MFA no root, e um usuário ou role IAM para você
- `aws` CLI v2, `terraform` >= 1.10, `terragrunt`, `kubectl`, `helm`, `jq`
- Para a fase local: `docker` e `kind`

## Como usar

### 0. Local (custo zero)

```bash
make local-up        # kind + Istio + Argo CD + Prometheus/Grafana
make local-down
```

### 1. Bootstrap (uma vez)

```bash
cp bootstrap/terraform.tfvars.example bootstrap/terraform.tfvars   # preencha
make bootstrap
```

Anote `account_id` e `github_actions_role_arn`.

### 2. Configurar o ambiente

Edite `live/lab/env.hcl`: `account_id`, seu ARN em `admin_principal_arns` e, de preferência, `public_access_cidrs = ["SEU_IP/32"]`.

### 3. Subir

```bash
make plan
make apply           # ~20 min
make kubeconfig
kubectl get nodes
```

### 4. Destruir (sempre ao fim da sessão)

```bash
make destroy
```

> **Por que um script?** Ingress (ALB) e nodes do Karpenter são criados pelo Kubernetes, não pelo Terraform. Sem removê-los antes, o destroy da VPC trava. O `scripts/destroy.sh` cuida disso.

### Pela pipeline

No GitHub, crie as variáveis `AWS_ROLE_ARN` e `AWS_REGION` e um environment `lab`. Depois: **Actions → cluster → Run workflow**.

## Custo estimado (us-east-1)

| Item | Aproximado |
|---|---|
| Control plane EKS | US$ 0,10/h |
| 2× t3.large (system) | US$ 0,17/h |
| NAT Gateway | US$ 0,045/h + tráfego |
| Nodes do Karpenter (spot) | variável, centavos/h |
| **Sessão de 4h** | **~US$ 1,50 a 2,50** |

Esquecer ligado por um mês passa de US$ 250. O budget do bootstrap avisa por e-mail.

## Decisões de design

- **IRSA por addon**: a role do node não tem `AmazonEKS_CNI_Policy` nem acesso a S3, Secrets Manager etc. Cada controller tem a sua role, com permissão mínima.
- **IMDS hop limit 1** nos nodes do Karpenter: pods não conseguem pegar a credencial do node, então são obrigados a usar IRSA.
- **Access Entries** em vez do ConfigMap `aws-auth`.
- **Addons gerenciados** (`bootstrap_self_managed_addons = false`): versão controlada no código.
- **Versões centralizadas** no `env.hcl`: atualizar o cluster é um PR de uma linha.
- **Mesmos values** no kind e no EKS: o que funciona em casa funciona na AWS.
- **State no S3 com lock nativo** (`use_lockfile`), sem DynamoDB.
- **arm64 habilitado** nos NodePools: Graviton é mais barato, e workloads arm64 não ficam presos.

## Troubleshooting comum

- **Karpenter não cria spot**: a conta precisa da service-linked role. Rode `aws iam create-service-linked-role --aws-service-name spot.amazonaws.com` (se já existir, dá erro e está tudo certo).
- **`kubectl` sem permissão**: seu ARN não está em `admin_principal_arns`. Com SSO, o ARN é da role `AWSReservedSSO_...`, não do usuário.
- **Destroy travado na VPC**: sobrou ALB ou ENI. Veja no console EC2 > Load Balancers e Network Interfaces.
