# Casos de troubleshooting

Cinco falhas comuns em ambiente Windows com Active Directory, causadas de propósito no laboratório e resolvidas como em um chamado de suporte. Cada caso segue o formato **sintoma → causa → diagnóstico → solução**.

| # | Problema | Ferramenta principal de diagnóstico |
| --- | --- | --- |
| 1 | DNS errado na estação | `ipconfig /all`, `nslookup` |
| 2 | Serviço DHCP parado | `ipconfig`, `Get-Service` |
| 3 | Conta de usuário bloqueada | `Search-ADAccount -LockedOut` |
| 4 | GPO não aplicada | `gpresult /r`, Active Directory Users and Computers |
| 5 | Acesso negado à pasta compartilhada | `Get-ADGroupMember` |

---

## Caso 1 — DNS errado na estação

- **Sintoma:** usuário que já tinha logado antes ainda entra no computador (login em cache), mas perde o acesso à pasta compartilhada. Usuário que nunca logou naquele PC não consegue entrar.
- **Causa:** o DNS da estação foi alterado manualmente para `8.8.8.8`. Com um DNS externo, o PC não encontra o domínio `lab.local` nem o controlador de domínio.
- **Diagnóstico:**
  - `ipconfig /all` mostra `Servidores DNS: 8.8.8.8` em vez de `192.168.10.10`.
  - `nslookup lab.local` falha com *No response from server*.
- **Solução:** voltar a configuração de DNS da placa de rede para automático (DHCP) e rodar `ipconfig /flushdns`. O DNS volta para `192.168.10.10` e o `nslookup lab.local` responde.

| Antes | Depois |
| --- | --- |
| ![DNS errado](../prints/caso1-dns-antes.png) | ![DNS corrigido](../prints/caso1-dns-depois.png) |

> Observação: o `nslookup` mostra `Servidor: UnKnown` porque o laboratório não tem zona de pesquisa reversa configurada. A resolução de `lab.local` funciona normalmente.

---

## Caso 2 — Serviço DHCP parado

- **Sintoma:** a estação fica sem acesso à rede, sem IP válido.
- **Causa:** o serviço DHCP do servidor foi parado com `Stop-Service DHCPServer`.
- **Diagnóstico:**
  - Na estação, `ipconfig /release` seguido de `ipconfig /renew` falha.
  - `ipconfig` mostra um endereço `169.254.x.x` (APIPA): o Windows não recebeu resposta do DHCP e se atribuiu um IP sozinho.
  - No servidor, `Get-Service DHCPServer` mostra o serviço como `Stopped`.
- **Solução:** `Start-Service DHCPServer` no servidor e `ipconfig /renew` na estação. O PC volta a receber `192.168.10.100`.

| Antes (APIPA) | Depois |
| --- | --- |
| ![IP 169.254](../prints/caso2-dhcp-antes.png) | ![IP do DHCP](../prints/caso2-dhcp-depois.png) |

> Este problema também aconteceu de verdade durante a montagem: a estação foi ligada antes de o servidor terminar de iniciar o DHCP e recebeu um IP 169.254. A lição foi ligar sempre o servidor primeiro.

---

## Caso 3 — Conta de usuário bloqueada

- **Sintoma:** depois de errar a senha 5 vezes, o usuário recebe a mensagem de que a conta foi bloqueada.
- **Causa:** a política de bloqueio do domínio (5 tentativas, 15 minutos), configurada com `Set-ADDefaultDomainPasswordPolicy`.
- **Diagnóstico:** no servidor, `Search-ADAccount -LockedOut` lista a conta `ana.souza` com `LockedOut: True`.
- **Solução:** `Unlock-ADAccount ana.souza`. O usuário volta a entrar com a senha correta.

![Conta bloqueada e desbloqueio](../prints/caso3-conta-bloqueada.png)

---

## Caso 4 — GPO não aplicada

- **Sintoma:** o usuário perde a unidade de rede F: e o Painel de Controle deixa de estar bloqueado.
- **Causa:** a conta foi movida da OU `LAB/Usuarios`, onde as GPOs estão vinculadas, para o contêiner padrão `Users`. GPO só se aplica a objetos dentro da OU onde ela está vinculada.
- **Diagnóstico:**
  - Na estação, `gpresult /r` mostra o usuário em `CN=Users` e nenhuma GPO aplicada (`N/A`).
  - No Active Directory Users and Computers, a conta aparece fora da OU `Usuarios`.
- **Solução:** mover a conta de volta para `LAB/Usuarios`, rodar `gpupdate /force` e fazer um novo login. O `gpresult /r` passa a listar **Mapear Financeiro** e **Bloquear Painel**.

| Antes (fora da OU) | Depois |
| --- | --- |
| ![Sem GPO](../prints/caso4-gpo-antes.png) | ![GPOs aplicadas](../prints/caso4-gpo-depois.png) |

---

## Caso 5 — Acesso negado à pasta compartilhada

- **Sintoma:** o usuário perde a unidade F: e, ao abrir `\\DC01\Financeiro`, recebe *Você não tem permissão para acessar*.
- **Causa:** o usuário foi removido do grupo `GRP-Financeiro`, que é o único com permissão na pasta.
- **Diagnóstico:** no servidor, `Get-ADGroupMember GRP-Financeiro` mostra que o usuário não faz mais parte do grupo.
- **Solução:** `Add-ADGroupMember GRP-Financeiro -Members carla.mendes` e um novo login do usuário. A participação em grupos só é lida no login, então a correção não vale até o usuário sair e entrar de novo.

![Acesso negado](../prints/caso5-acesso-negado.png)
