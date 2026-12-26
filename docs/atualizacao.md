# Atualizar uma instalação

[← README](../README.md) · [Logs](logs.md) · [Auditoria](auditoria.md)

Para atualizar, **não é preciso desinstalar nem refazer nada**. Basta copiar a versão nova dos scripts para o servidor e rodar o instalador com o **mesmo nome de perfil**:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-pfSenseBackup.ps1 -Name FWCLIENTE
```

## O que o instalador faz numa atualização

Ele identifica a versão do perfil pelo campo `SchemaVersion` do `config\<Nome>.json`. Um perfil sem esse campo é da versão 1.

```
==> Atualizacao: perfil 'FWCLIENTE' da versao 1 encontrado -> versao 2 (2.0.0)
    OK  mantidos sem perguntar: firewall, porta, usuario, chave, senha, certificado fixado, horario, retencao e tarefa do backup
    OK  sera feito: copiar os scripts novos, completar o config JSON e perguntar SO o que e novo (logs e relatorio)
```

| | Na atualização |
|---|---|
| Firewall, porta, usuário | mantidos |
| Chave AES e senha cifrada | mantidas (não pergunta a senha) |
| Certificado fixado (pin) | mantido. Se o certificado mudou, o instalador **para** e pede `-TrustNewCert`, como sempre |
| Horário, retenção, cópia externa, criptografia | mantidos (não pergunta) |
| Campos editados à mão no JSON | preservados |
| Scripts em `C:\pfSense-Backup` | substituídos pelos novos |
| Campos novos no JSON | acrescentados com o valor padrão |
| **Perguntas** | **só o que é novo**: ativar a coleta de logs (e o LightSquid, se existir) |
| Tarefa do backup | recriada com os mesmos valores |
| Verificação do usuário e backup de teste | feitos, como numa instalação |

### Versão de correção (mesmo formato de perfil)

Quando muda só o programa e não o formato do perfil (por exemplo, da 2.1.2 para a 2.1.3), o instalador **não pergunta nada**: mantém todos os valores, copia os scripts, recria as tarefas e testa.

```
==> Atualizacao: pfSense-Backup 2.1.2 -> 2.1.3 (perfil 'FWCLIENTE', mesmo formato: versao 3)
```

No modo SSH ele compara a linha da chave com a da versão anterior. Se for igual, avisa que **não há nada a fazer no pfSense**. Se mudou, mostra em vermelho que a linha precisa ser trocada no User Manager.

Rodar de novo um perfil **já atualizado** funciona como antes: o instalador mostra cada valor atual entre colchetes, e ENTER mantém.

## Sem perguntas (vários servidores)

```powershell
# atualiza e mantem os logs desligados
.\Install-pfSenseBackup.ps1 -Name FWCLIENTE -Yes

# atualiza e ja liga os logs
.\Install-pfSenseBackup.ps1 -Name FWCLIENTE -Logs -Yes
```

## Versões

| Versão | `SchemaVersion` | Novidades |
|---|---|---|
| 1 | (sem o campo) | Backup diário do `config.xml`, pinning, status para o Zabbix, cópia externa, criptografia |
| 2.0.0 | `2` | [Relatório de auditoria](auditoria.md), [coleta de logs](logs.md) (com a planilha de visitantes e o LightSquid) e atualização sem refazer o processo |
| 2.1.0 | `3` | Logs **pelo SSH com chave travada**: completos (inclusive firewall e autenticação), sem lacuna e quase sem peso no pfSense. Suricata por interface. Na atualização da 2.0, o instalador pergunta só o modo (SSH ou WebGUI) |
| 2.1.2 | `3` | Correções no Windows Server 2016 (PowerShell 5.1) e no pfSense (shell `tcsh`). Quem já instalou a 2.1.x: rodar o instalador de novo e **trocar a chave** no User Manager pela linha nova de `config\<Nome>-chave-ssh-pfsense.txt` |
| 2.1.3 | `3` | Suricata: cada interface na sua pasta (`descr` em CDATA no `config.xml` virava `System.Xml.XmlElement`). Atualização de correção sem perguntas, e aviso se a linha da chave mudou |
| 2.1.4 | `3` | Squid no modo SSH: leitura liberada sem mexer no dono da pasta, log vazio vira `VAZIO` em vez de `FALTA`, linhas no dia certo e giro diário sem duplicar. A chave **não muda**. Quem coleta o Squid: **baixar de novo** o [script de permissões](logs.md#preparar-o-pfsense) no pfSense |
| 2.1.5 | `3` | O instalador volta a ligar os logs pelo SSH com o pfSense 2.9: a chave do firewall é lida pelo `ssh` quando o `ssh-keyscan` do Windows falha. A chave **não muda** |
