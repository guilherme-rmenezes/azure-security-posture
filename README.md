# Azure Security Posture Lab

Laboratório de postura de segurança no Azure. Subo um ambiente com falhas de propósito usando Terraform, detecto cada uma, corrijo por código e depois tento quebrar de novo para ver se o bloqueio funciona.

```mermaid
flowchart LR
  TF[Terraform] --> RG[Recursos do laboratório]
  RG --> PO[Azure Policy]
  RG --> DF[Defender for Cloud]
  PO --> WB[Workbook]
  DF --> WB
  RG --> AL[Activity Log]
  AL --> LA[Log Analytics]
  AL --> AT[Alertas com envio por email]
```

## O que foi montado

| Falha (antes) | Como é detectada | Correção (depois) | MCSB |
|---|---|---|---|
| Blob com acesso anônimo | Azure Policy | Container privado e efeito Deny | DP-2 |
| SSH e RDP abertos para a internet | Policy própria | Regras removidas e efeito Deny | NS-1 |
| Key Vault sem purge protection | Azure Policy e Defender | Proteção ativada | DP-8 |
| Identidade com Owner sem precisar | Revisão de IAM | Reader | PA-7 |

A variável `fase` controla tudo: `antes` cria o ambiente vulnerável com a iniciativa em Audit, `depois` corrige e muda a iniciativa para Deny.

## Resultado

| | Antes | Depois |
|---|---|---|
| Recursos em conformidade | 0 de 3 | 3 de 3 |
| Políticas fora de conformidade | 3 de 4 | 0 de 4 |

Antes:

![Policy antes](prints/antes/05-policy-baseline-nao-conforme.png)
![NSG antes](prints/antes/02-nsg-portas-abertas.png)

Depois:

![Policy depois](prints/depois/05-policy-em-conformidade.png)
![NSG depois](prints/depois/01-nsg-sem-regras-abertas.png)

Os demais prints estão em [prints](prints) e as saídas do terminal em [evidencias](evidencias), incluindo os dois testes barrados com `RequestDisallowedByPolicy`.

## O que apareceu nos testes

**Regras do NSG continuavam depois do apply.** A primeira versão usava um bloco `dynamic "security_rule"`. Com o bloco vazio, o provider mantém as regras que já existem. A solução foi usar a sintaxe de atributo, em que uma lista vazia remove tudo.

**A policy deixava criar uma regra SSH avulsa.** Ela avaliava só o recurso NSG. Uma regra criada sozinha é um recurso filho (`securityRules`) e passava direto. A definição agora cobre os dois casos.

**O Azure Policy e o Defender não respondem na hora.** A conformidade e as recomendações levam de minutos a horas para atualizar.

## Limitações

- A policy de portas olha `destinationPortRange` com 22, 3389 ou `*`. Listas (`destinationPortRanges`) e faixas como `20-30` não são cobertas.
- A detecção do Owner é manual, pela revisão do IAM.
- O state fica local.

## Como executar

1. `az login`
2. Copiar `terraform.tfvars.example` para `terraform.tfvars` e preencher
3. Ajustar em `monitor.tf` a data inicial do orçamento para o mês atual
4. `terraform init`
5. `terraform apply -var fase=antes`
6. Registrar o estado inicial
7. `terraform apply -var fase=depois`
8. `terraform destroy`

Não usar em produção nem em tenant de empresa.

## Custo

Sem máquinas virtuais. Usa o Foundational CSPM (gratuito), alertas de Activity Log, um workspace com limite diário e um orçamento com aviso por email.

## Em produção eu faria

- Policy aplicada no management group
- State em backend remoto
- Pipeline com revisão do plan antes do apply
- Identidade federada no CI, sem segredo armazenado
