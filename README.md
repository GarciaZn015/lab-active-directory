# Laboratório Active Directory — Windows Server 2022

Laboratório prático de infraestrutura Windows montado em máquinas virtuais para treinar as rotinas de **Suporte Técnico N1 / Help Desk**: Active Directory, DNS, DHCP, GPO, permissões NTFS, automação com PowerShell e troubleshooting.

**Autor:** Matheus Garcia — Engenheiro da Computação, pós-graduando em Cybersecurity · [LinkedIn](https://linkedin.com/in/matheus-garcia29)

---

## Resumo

| Item | Configuração |
| --- | --- |
| Virtualização | Oracle VirtualBox, rede interna isolada (`labnet`) |
| Servidor | **DC01** — Windows Server 2022 Standard (avaliação), IP fixo `192.168.10.10` |
| Estação | **PC01** — Windows 11 Enterprise (avaliação), IP via DHCP |
| Domínio | `lab.local` (NetBIOS `LAB`) |
| Serviços | Active Directory Domain Services, DNS, DHCP, compartilhamento de arquivos |
| Rede | `192.168.10.0/24`, escopo DHCP `192.168.10.100–200` |

![VMs no VirtualBox](prints/01-vms-virtualbox.png)

---

## O que foi feito

### 1. Servidor com IP fixo
Instalação do Windows Server 2022 com interface gráfica, IP fixo `192.168.10.10` e nome `DC01`, configurados via PowerShell (`New-NetIPAddress`, `Rename-Computer`).

![ipconfig do DC01](prints/02-ipconfig-dc01.png)

### 2. Active Directory e DNS
Promoção do servidor a controlador de domínio da floresta `lab.local`, com DNS integrado.

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName "lab.local" -DomainNetbiosName "LAB" -InstallDns
```

| Get-ADDomain | Zona DNS lab.local |
| --- | --- |
| ![Get-ADDomain](prints/03-get-addomain.png) | ![DNS](prints/04-dns-zona-lab-local.png) |

### 3. DHCP
Instalação e **autorização** do DHCP no AD, escopo `192.168.10.100–200` com as opções 006 (DNS `192.168.10.10`) e 015 (domínio `lab.local`).

```powershell
Install-WindowsFeature DHCP -IncludeManagementTools
Add-DhcpServerInDC -DnsName "dc01.lab.local" -IPAddress 192.168.10.10
Add-DhcpServerv4Scope -Name "LAB" -StartRange 192.168.10.100 -EndRange 192.168.10.200 -SubnetMask 255.255.255.0 -State Active
Set-DhcpServerv4OptionValue -ScopeId 192.168.10.0 -DnsServer 192.168.10.10 -DnsDomain "lab.local"
```

![Escopo DHCP](prints/05-dhcp-escopo.png)

### 4. Estação no domínio
Instalação do Windows 11 Enterprise, recebimento de IP pelo DHCP e ingresso no domínio com `Add-Computer` e `Rename-Computer`.

### 5. Rotina de Help Desk no AD
- Estrutura de OUs: `LAB/Usuarios`, `LAB/Computadores`, `LAB/Grupos`.
- Grupos de segurança por setor: `GRP-Financeiro` e `GRP-RH`.
- Criação de usuários com troca de senha obrigatória no primeiro login.
- Política de bloqueio: 5 tentativas erradas bloqueiam a conta por 15 minutos.
- Chamados simulados: reset de senha, desbloqueio de conta, desativação de usuário e troca de setor, pela interface e por PowerShell (`Set-ADAccountPassword`, `Unlock-ADAccount`, `Disable-ADAccount`, `Add-ADGroupMember`).

| Usuários na OU | Grupos | Login do usuário no PC01 |
| --- | --- | --- |
| ![OUs](prints/06-arvore-ous-usuarios.png) | ![Grupos](prints/07-grupos.png) | ![Login](prints/08-login-ana-pc01.png) |

### 6. Pasta compartilhada, NTFS e GPOs
- Pasta `\\DC01\Financeiro` com permissão NTFS **Modify** apenas para `GRP-Financeiro`. A herança foi desativada e o grupo `Users` foi removido.
- GPO **Mapear Financeiro**: mapeia a unidade F: com *item-level targeting* pelo grupo `GRP-Financeiro`.
- GPO **Bloquear Painel**: bloqueia o Painel de Controle e as Configurações para os usuários da OU.
- Teste: usuária do Financeiro recebe o F: automaticamente. Usuário do RH não vê a unidade e recebe acesso negado na pasta.

| Permissão NTFS | GPOs vinculadas à OU |
| --- | --- |
| ![NTFS](prints/09-pasta-ntfs.png) | ![GPOs](prints/10-gpos-vinculadas.png) |

| Unidade F: para o Financeiro | Painel de Controle bloqueado |
| --- | --- |
| ![Unidade F](prints/11-unidade-f-ana.png) | ![Painel bloqueado](prints/12-painel-bloqueado.png) |

### 7. Automação com PowerShell
Script [`criar-usuarios.ps1`](scripts/criar-usuarios.ps1) que lê um CSV, cria os usuários na OU correta, adiciona cada um ao grupo do seu setor e trata erros com `try/catch`. A senha inicial é pedida na hora e não fica gravada no script.

| CSV de entrada | Script |
| --- | --- |
| ![CSV](prints/14-csv-usuarios.png) | ![Script](prints/15-script-powershell.png) |

Resultado: um usuário criado pelo script recebe a unidade F: no primeiro login, sem nenhuma configuração individual. AD, grupos e GPO trabalhando juntos.

![Usuário novo com unidade F](prints/16-usuario-novo-unidade-f.png)

### 8. Troubleshooting
Cinco falhas causadas de propósito e resolvidas no formato de chamado. Detalhes, comandos e prints de antes e depois em [**troubleshooting/casos.md**](troubleshooting/casos.md).

| # | Problema | Diagnóstico | Solução |
| --- | --- | --- | --- |
| 1 | DNS errado na estação | `ipconfig /all`, `nslookup` | DNS automático + `ipconfig /flushdns` |
| 2 | DHCP parado (IP 169.254) | `ipconfig`, `Get-Service` | `Start-Service DHCPServer` + `ipconfig /renew` |
| 3 | Conta bloqueada | `Search-ADAccount -LockedOut` | `Unlock-ADAccount` |
| 4 | GPO não aplicada | `gpresult /r` | Usuário de volta à OU certa + novo login |
| 5 | Acesso negado na pasta | `Get-ADGroupMember` | Usuário de volta ao grupo + novo login |

---

## Problemas reais durante a montagem

Além dos casos simulados, estes problemas apareceram de verdade e foram resolvidos durante o laboratório:

| Problema | Causa | Solução |
| --- | --- | --- |
| Instalador do Windows Server não encontrava o disco | Disco virtual fora de um controlador reconhecido | Disco e ISO no controlador SATA (AHCI) |
| *An operating system wasn't found* | Instalação interrompida no meio | Partições apagadas e instalação refeita até o fim |
| Windows 11 recusando TPM 2.0 e Inicialização Segura na VM | Verificação de requisitos do instalador | Chaves `LabConfig` no registro durante a instalação |
| Partição pequena demais para o Windows 11 | Disco virtual de 50 GB | Disco ampliado para 64 GB no Gerenciador de Mídia |
| Estação com IP 169.254 | Estação ligada antes de o DHCP do servidor iniciar | `ipconfig /renew` e o servidor ligado sempre primeiro |
| Erro ao renomear após ingressar no domínio | AD ainda processando o ingresso | `Rename-Computer -DomainCredential` |
| Script criou contas desativadas | Senha inicial fora da política de complexidade do domínio | Contas corrigidas e script melhorado com `try/catch` |
| Unidade F: não aparecia para o usuário | Mapeamento e grupos só são aplicados no login | `gpupdate /force` + logoff e novo login |

---

## O que aprendi
- Como DHCP, DNS e Active Directory dependem um do outro: sem IP não há DNS, e sem DNS a estação não encontra o domínio.
- A diferença entre conta local e conta de domínio, e por que uma estação precisa ingressar no domínio.
- Organizar usuários por OU e grupos, e controlar acesso com permissões NTFS e GPO em vez de configurar máquina por máquina.
- Diagnosticar problemas com `ipconfig`, `nslookup`, `gpresult` e cmdlets do módulo ActiveDirectory antes de mudar qualquer configuração.
- Automatizar tarefas repetitivas com PowerShell, tratando erros e sem expor senhas.

## Estrutura do repositório

```
lab-active-directory/
├── README.md
├── scripts/
│   ├── criar-usuarios.ps1
│   └── usuarios-exemplo.csv
├── troubleshooting/
│   └── casos.md
└── prints/
```

## Próximos passos
- Integração com Microsoft 365 / Entra ID (ambiente híbrido).
- Segundo controlador de domínio para redundância.
- Zona de pesquisa reversa no DNS.
