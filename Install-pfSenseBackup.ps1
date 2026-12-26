<#
.SYNOPSIS
    Cadastra (ou remove) um firewall pfSense no backup automatico.

.DESCRIPTION
    PRE-REQUISITO OBRIGATORIO (no pfSense, antes de rodar):
      - grupo  BACKUP-PFSENSE  com SO o privilegio
        "WebCfg - Diagnostics: Backup & Restore"
      - usuario dedicado (padrao srvbackup-pfsense) membro SO desse grupo
    O instalador confere isso de verdade (login + acesso ao backup + ausencia
    de privilegios extras) e RECUSA criar a tarefa se estiver errado.
    Os nomes padrao ficam no bloco "PADROES" do param() abaixo - mude ali
    ou passe por parametro (-User, -GroupName...).

    Antes de tudo, identifica o Windows (nome, build, 32/64 bits) e avisa se
    ele traz o curl.exe de fabrica (build 17134+: Windows 10 1803 / Server 2019)
    ou se vai ser preciso baixar (Server 2016 / 2012 R2 - so com sua concordancia).

    Faz, de uma vez, todo o setup de um perfil novo:
      1. cria a estrutura em <BaseDir> (config, secrets, backups, logs)
      2. trava as permissoes da pasta (so SYSTEM + Administradores, por SID,
         funciona em Windows em portugues ou ingles); o conteudo herda
      3. copia o Backup-pfSense.ps1 para <BaseDir> (se rodado de outra pasta)
      .  confere o curl.exe; se faltar (Server 2016/2012 R2), explica e, com a
         sua concordancia, baixa o curl oficial para <BaseDir>\bin\curl.exe
      4. gera a chave AES do perfil e grava a senha do pfSense cifrada
      5. testa a porta da WebGUI e FIXA a chave do certificado (pinning): dai
         em diante o backup recusa conversar com qualquer outro equipamento
      6. grava config\<Nome>.json
      7. registra a origem "pfSense-Backup" no Log de Aplicativo
      8. VERIFICA o usuario no pfSense (obrigatorio; reprova se errado)
      9. cria a tarefa agendada diaria como SYSTEM
     10. roda um backup de teste

    Pode ser rodado de novo para o mesmo perfil: atualiza o JSON e a tarefa,
    mantem chave, senha e o certificado fixado (use -UpdatePassword para
    trocar a senha, -TrustNewCert se o certificado da WebGUI foi renovado).
    Campos editados a mao no JSON (Retries, MaxTime...) sao preservados.

    VERSAO 2 (logs e auditoria) - tudo opcional e pelo MESMO usuario/senha/certificado:
      - relatorio de auditoria em HTML a cada backup que muda a configuracao
        (auditoria\<Nome>\), gerado pelo Relatorio-pfSense.ps1
      - coleta dos logs do pfSense (sistema, portal de visitantes, VPNs, DHCP,
        DNS, firewall, pfBlockerNG, Suricata, Squid/SquidGuard e LightSquid)
        em pastas por categoria e dia, mais a planilha dos visitantes, pelo
        Logs-pfSense.ps1 numa segunda tarefa (de hora em hora por padrao)
    ATUALIZACAO: rodar este instalador num servidor que ja tem um perfil da
    versao anterior so ATUALIZA: mantem chave, senha, certificado fixado,
    horario, retencao e tarefa; copia os scripts novos, completa o JSON e
    pergunta somente o que e novo (logs). Nada precisa ser refeito.

.PARAMETER Name
    Nome curto do perfil: letras, numeros, - e _. Vira nome de arquivo e de
    tarefa. Ex.: FWMATRIZ, FWFILIAL.

.PARAMETER FwHost
    IP ou nome do pfSense, como o servidor enxerga (normalmente o IP da LAN).

.PARAMETER Port
    Porta HTTPS da WebGUI (System > Advanced > Admin Access). Padrao 443.
    Se nao for informada, o instalador PERGUNTA, mostrando o padrao entre
    colchetes ([443] num cadastro novo, ou a porta ja salva no perfil):
    ENTER mantem, ou digite a porta (ex.: 11443). Informando -Port (ou -Yes),
    nao pergunta. A porta fica salva no config\<Nome>.json.

.PARAMETER User
    Usuario dedicado do pfSense, membro do grupo de backup. Padrao
    srvbackup-pfsense. "admin" e "root" sao recusados.

.PARAMETER GroupName
    Nome do grupo de backup no pfSense (so usado nas mensagens/instrucoes;
    a verificacao e feita pelo efeito do privilegio). Padrao BACKUP-PFSENSE.

.PARAMETER Yes
    Nao pergunta nada (automacao): assume que o pre-requisito do pfSense foi
    feito, usa a porta salva (ou 443), aceita o certificado da WebGUI no
    primeiro cadastro e AUTORIZA baixar o curl oficial se ele faltar.

.PARAMETER Time
    Horario diario da tarefa (HH:mm, 24h). Padrao 02:00. Se nao for informado,
    o instalador PERGUNTA, mostrando o valor atual entre colchetes (ENTER mantem).

.PARAMETER KeepDays
    Apaga backups mais velhos que N dias. Padrao 90. Perguntado se faltar.

.PARAMETER MinKeep
    Sempre preserva os N backups mais recentes, mesmo velhos. Padrao 10.
    Perguntado se faltar.

.PARAMETER IncludeRRD
    Inclui os graficos RRD no backup (arquivo bem maior).

.PARAMETER Encrypt
    Pede ao pfSense o backup criptografado (.xml.enc). Pergunta a senha de
    criptografia e guarda cifrada. Guarde essa senha em local seguro: sem ela
    o backup nao restaura.

.PARAMETER CopyTo
    (Opcional) Pasta FORA deste servidor (ex.: \\nas\backups\pfsense) para
    onde cada backup validado e copiado, em <CopyTo>\<Nome>\, com a mesma
    retencao. Protege contra perder os backups junto com o servidor (falha de
    disco, ransomware). A tarefa roda como SYSTEM, que acessa a rede como a
    CONTA DO COMPUTADOR (DOMINIO\SERVIDOR$): de permissao de escrita a ela no
    compartilhamento. Recomendado junto com -Encrypt. Use -CopyTo '' para
    desligar.

.PARAMETER CurlPath
    Caminho do curl.exe. Normalmente nao precisa: o instalador procura em
    C:\Windows\System32\curl.exe (Windows 10 1803+ / Server 2019+), em
    <BaseDir>\bin\curl.exe e no PATH. Se nao achar (Server 2016/2012 R2), ele
    EXPLICA e PERGUNTA se pode baixar o curl oficial de https://curl.se/windows/
    para <BaseDir>\bin\curl.exe. Nada e instalado no Windows: e so esse arquivo.

.PARAMETER TrustNewCert
    Aceita um certificado da WebGUI diferente do fixado no cadastro. Use so
    depois de confirmar que a troca foi legitima (certificado renovado).

.PARAMETER BaseDir
    Pasta da instalacao. Padrao C:\pfSense-Backup. Sem espacos no caminho.

.PARAMETER UpdatePassword
    Pede de novo a senha do pfSense (e a de criptografia, se -Encrypt).

.PARAMETER NoTest
    Pula a verificacao do usuario e o backup de teste (ex.: pfSense
    inacessivel no momento da instalacao). Nao recomendado.

.PARAMETER Uninstall
    Remove a tarefa, o JSON e os segredos do perfil. Os backups ficam.

.EXAMPLE
    .\Install-pfSenseBackup.ps1 -Name FWCLIENTE -FwHost 192.168.1.1
    (usa usuario srvbackup-pfsense e porta 443, os padroes)

.EXAMPLE
    .\Install-pfSenseBackup.ps1 -Name FWFILIAL -FwHost 10.0.0.1 -Port 10443 -User backup.filial

.EXAMPLE
    .\Install-pfSenseBackup.ps1 -Name FWCLIENTE -Encrypt -CopyTo \\NAS01\Backups\pfSense

.EXAMPLE
    .\Install-pfSenseBackup.ps1 -Name FWCLIENTE -UpdatePassword

.EXAMPLE
    .\Install-pfSenseBackup.ps1 -Name FWCLIENTE -TrustNewCert

.EXAMPLE
    .\Install-pfSenseBackup.ps1 -Name FWCLIENTE -Uninstall
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9_-]+$')]
    [string]$Name,

    [string]$FwHost,

    # ======================= PADROES (edite aqui) =======================
    # Valores usados quando o parametro nao e informado na linha de comando.
    [string]$User      = 'srvbackup-pfsense',   # usuario dedicado no pfSense
    [string]$GroupName = 'BACKUP-PFSENSE',      # grupo com o privilegio de backup
    [ValidateRange(1, 65535)][int]$Port = 443,  # porta HTTPS da WebGUI
    [ValidatePattern('^([01]\d|2[0-3]):[0-5]\d$')][string]$Time = '02:00',
    [ValidateRange(1, 3650)][int]$KeepDays = 90,
    [ValidateRange(1, 1000)][int]$MinKeep = 10,
    [ValidatePattern('^[^ ]+$')][string]$BaseDir = 'C:\pfSense-Backup',
    # ===================================================================

    [string]$CopyTo,

    [string]$CurlPath,

    [switch]$IncludeRRD,
    [switch]$Encrypt,
    [switch]$UpdatePassword,
    [switch]$TrustNewCert,
    [switch]$NoTest,
    [switch]$Yes,
    [switch]$Uninstall,

    # ------------------- versao 2: logs e auditoria -------------------
    [switch]$Logs,                               # liga a coleta de logs sem perguntar
    [switch]$NoLogs,                             # desliga a coleta de logs
    [string]$LogSources,                         # ex.: 'sistema,portal,openvpn,firewall'
    [ValidateRange(5, 720)][int]$LogEvery = 60,          # minutos entre coletas (schtasks: ate 720)
    [ValidateRange(500, 200000)][int]$LogLines = 10000,  # (modo web) linhas pedidas por log a cada coleta
    [ValidateRange(30, 3650)][int]$LogKeepDays = 400,    # dias guardados
    [string]$LogsGroup = 'LOGS-PFSENSE',         # grupo com os privilegios de logs (so nas instrucoes)
    [string]$LightSquidUrl,                      # ex.: http://172.16.10.1:7445  ('' desliga)
    [string]$LightSquidUser,
    [switch]$UpdateLightSquidPassword,
    [switch]$NoReport,                           # nao gera o relatorio de auditoria

    # ------------- versao 2.1: logs pelo SSH (chave travada) -------------
    [ValidateSet('ssh', 'web')][string]$LogTransport,    # ssh = arquivos completos (recomendado); web = telas da WebGUI
    [ValidateRange(1, 65535)][int]$SshPort,             # porta do SSH do pfSense (System > Advanced > Admin Access)
    [string]$SshFrom,                            # IP deste servidor visto pelo pfSense (trava da chave)
    [switch]$TrustNewSshKey                      # aceita uma chave SSH do pfSense diferente da fixada
)

$ErrorActionPreference = 'Stop'
$EventSource = 'pfSense-Backup'
$TaskName    = "pfSense Backup - $Name"
$SidSystem   = '*S-1-5-18'      # NT AUTHORITY\SYSTEM
$SidAdmins   = '*S-1-5-32-544'  # BUILTIN\Administrators / Administradores

$CfgDir   = Join-Path $BaseDir 'config'
$SecDir   = Join-Path $BaseDir 'secrets'
$CfgFile  = Join-Path $CfgDir  "$Name.json"
$KeyFile  = Join-Path $SecDir  "$Name.key"
$PassFile = Join-Path $SecDir  "$Name.pass"
$EncFile  = Join-Path $SecDir  "$Name.encpass"
$Engine   = Join-Path $BaseDir 'Backup-pfSense.ps1'
$LogsEngine   = Join-Path $BaseDir 'Logs-pfSense.ps1'
$ReportEngine = Join-Path $BaseDir 'Relatorio-pfSense.ps1'
$LsPassFile   = Join-Path $SecDir  "$Name.lightsquid.pass"
$LogsTaskName = "pfSense Logs - $Name"
$SshKeyFile   = Join-Path $SecDir  "$Name.ssh_ed25519"
$KnownHosts   = Join-Path $SecDir  "$Name.known_hosts"
$KeyLineFile  = Join-Path $CfgDir  "$Name-chave-ssh-pfsense.txt"
$ToolVersion   = '2.1.5'   # versao do pfSense-Backup
$SchemaVersion = 3         # versao do formato do config\<Nome>.json (1 = sem o campo; 3 = logs pelo SSH)
$DefaultLogSources = 'sistema,portal,openvpn,ipsec,dhcp,dns,gateways,firewall,pfblockerng,suricata,squid,squidguard,dhcp-concessoes'
$DefaultSshSources = 'sistema,autenticacao,portal,openvpn,ipsec,dhcp,dns,gateways,firewall,pfblockerng,suricata,squid,squidguard,dhcp-concessoes'

function Step([string]$m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Ok([string]$m)   { Write-Host "    OK  $m" -ForegroundColor Green }
# Roda um exe nativo devolvendo so o stdout (stderr descartado). No PS 5.1 com
# ErrorActionPreference=Stop, qualquer redirecionamento de stderr (2>&1, 2>$null)
# de exe nativo vira excecao fatal (NativeCommandError) - ex.: ssh -V, ssh-keyscan.
function Invoke-NativeQuiet([string]$Exe, [string[]]$ExeArgs, [switch]$MergeStderr) {
    $ErrorActionPreference = 'Continue'
    if ($MergeStderr) { return @(& $Exe @ExeArgs 2>&1 | ForEach-Object { "$_" }) }
    return @(& $Exe @ExeArgs 2>$null)
}
function Get-SshHostKey([string]$Keyscan, [string]$Ssh, [string]$H, [int]$P, [string]$U, [string]$KeyFile, [string]$Dir) {
    # Chave ed25519 do SSH do pfSense, numa linha pronta para o known_hosts ('' se nao respondeu).
    # O ssh-keyscan do Windows (OpenSSH 9.5) nao fala com o SSH do pfSense 2.9+ ("choose_kex:
    # unsupported KEX method sntrup761x25519..."), mas o ssh.exe da mesma pasta fala: ai a chave
    # vem de uma conexao com o ssh, que grava num arquivo temporario. A chave do servidor chega
    # antes do login, entao nao importa se o pfSense ainda recusa o usuario.
    $l = @(Invoke-NativeQuiet $Keyscan @('-T', '10', '-p', "$P", '-t', 'ed25519', $H) | Where-Object { $_ -match '^[^#]\S*\s+ssh-ed25519\s' })
    if ($l.Count -gt 0) { return [string]$l[0] }
    $tmp = Join-Path $Dir ('kh_' + [guid]::NewGuid().ToString('N'))
    try {
        Invoke-NativeQuiet $Ssh @('-n', '-T', '-p', "$P", '-i', $KeyFile, '-o', 'BatchMode=yes', '-o', 'IdentitiesOnly=yes',
            '-o', 'HostKeyAlgorithms=ssh-ed25519', '-o', 'StrictHostKeyChecking=accept-new', '-o', 'HashKnownHosts=no',
            '-o', "UserKnownHostsFile=$tmp", '-o', 'GlobalKnownHostsFile=none', '-o', 'ConnectTimeout=10', "$U@$H", 'sair') | Out-Null
        if (-not (Test-Path $tmp)) { return '' }
        $l = @(Get-Content $tmp | Where-Object { $_ -match '\sssh-ed25519\s' })
        if ($l.Count -gt 0) { return [string]$l[0] }
        return ''
    } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
}
function Warn([string]$m) { Write-Host "    !!  $m" -ForegroundColor Yellow }

function Read-ConfirmedSecret([string]$Prompt) {
    while ($true) {
        $a = Read-Host $Prompt -AsSecureString
        $b = Read-Host "$Prompt (confirme)" -AsSecureString
        $pa = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($a)
        $pb = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($b)
        try {
            $sa = [Runtime.InteropServices.Marshal]::PtrToStringAuto($pa)
            $sb = [Runtime.InteropServices.Marshal]::PtrToStringAuto($pb)
            if (-not $sa) { Warn 'vazia, digite de novo.'; continue }
            if ($sa -ceq $sb) { return $a }
            Warn 'as duas nao conferem, digite de novo.'
        } finally {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pa)
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pb)
        }
    }
}

function Save-Secret([securestring]$Secret, [string]$File, [byte[]]$Key) {
    ConvertFrom-SecureString -SecureString $Secret -Key $Key | Set-Content -Path $File -Encoding ASCII
}

function Get-DerElement([byte[]]$B, [int]$Start) {
    # Le o cabecalho (tag + tamanho) de um elemento DER e devolve onde o conteudo
    # comeca e onde o elemento termina.
    $i = $Start + 1
    $len = [int]$B[$i]; $i++
    if ($len -band 0x80) {
        $n = $len -band 0x7F; $len = 0
        for ($k = 0; $k -lt $n; $k++) { $len = ($len -shl 8) -bor [int]$B[$i]; $i++ }
    }
    return @{ Content = $i; End = $i + $len }
}

function Get-WebGuiCert([string]$H, [int]$P) {
    # Pega o certificado da WebGUI (sem validar: e autoassinado) e calcula o pin no
    # formato do curl: sha256//<base64 do SHA-256 da SubjectPublicKeyInfo>.
    # O .NET Framework nao exporta a SPKI pronta, entao ela e lida direto do DER:
    # Certificate > tbsCertificate > [versao], serial, algoritmo, emissor,
    # validade, titular, SPKI.
    $tcp = New-Object Net.Sockets.TcpClient
    try {
        $ar = $tcp.BeginConnect($H, $P, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne(5000)) { throw "sem resposta em ${H}:$P" }
        $tcp.EndConnect($ar)
        $aceitaTudo = [Net.Security.RemoteCertificateValidationCallback]{ param($s, $c, $ch, $e) $true }
        $ssl = New-Object Net.Security.SslStream($tcp.GetStream(), $false, $aceitaTudo)
        try {
            $ssl.AuthenticateAsClient($H, $null, [Security.Authentication.SslProtocols]::Tls12, $false)
            $cert = New-Object Security.Cryptography.X509Certificates.X509Certificate2($ssl.RemoteCertificate)
        } finally { $ssl.Dispose() }
    } finally { $tcp.Close() }

    $raw = $cert.RawData
    $p = (Get-DerElement $raw (Get-DerElement $raw 0).Content).Content
    if ($raw[$p] -eq 0xA0) { $p = (Get-DerElement $raw $p).End }       # [0] versao
    for ($n = 0; $n -lt 5; $n++) { $p = (Get-DerElement $raw $p).End }  # serial ... titular
    $spki = New-Object byte[] ((Get-DerElement $raw $p).End - $p)
    [Array]::Copy($raw, $p, $spki, 0, $spki.Length)

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $pin = 'sha256//' + [Convert]::ToBase64String($sha.ComputeHash($spki))
        $fp  = [BitConverter]::ToString($sha.ComputeHash($raw)) -replace '-', ':'
    } finally { $sha.Dispose() }
    return [pscustomobject]@{ Pin = $pin; Sha256 = $fp; Subject = $cert.Subject; NotAfter = $cert.NotAfter }
}

function Get-Existing([string]$Field, $Default) {
    # Valor ja gravado no JSON do perfil (campo editado a mao e preservado).
    if ($existing -and $null -ne $existing.$Field -and "$($existing.$Field)" -ne '') { return $existing.$Field }
    return $Default
}

# --------------------------- pre-requisitos ---------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Rode este script num PowerShell aberto como Administrador.'
}
if ($PSVersionTable.PSVersion.Major -lt 4 -or $PSVersionTable.PSVersion.Major -gt 5) {
    throw "Use o Windows PowerShell 4.0-5.1 (powershell.exe). Versao atual: $($PSVersionTable.PSVersion)."
}

# ----------------------------- remocao --------------------------------
if ($Uninstall) {
    Step "Removendo perfil '$Name'"
    # PS 5.1 + ErrorActionPreference=Stop transforma stderr de exe nativo em excecao
    $ErrorActionPreference = 'Continue'
    & schtasks.exe /Delete /TN $TaskName /F 2>&1 | Out-Null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0){ Ok "tarefa '$TaskName' removida" } else { Warn "tarefa '$TaskName' nao existia" }
    $ErrorActionPreference = 'Continue'
    & schtasks.exe /Delete /TN $LogsTaskName /F 2>&1 | Out-Null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0){ Ok "tarefa '$LogsTaskName' removida" }
    $stt = Join-Path $BaseDir "state\$Name"
    if (Test-Path $stt) { Remove-Item $stt -Recurse -Force; Ok "apagado $stt (controle da coleta de logs)" }
    foreach ($f in @($CfgFile, $KeyFile, $PassFile, $EncFile, $LsPassFile, $SshKeyFile, "$SshKeyFile.pub", $KnownHosts, $KeyLineFile)) {
        if (Test-Path $f) { Remove-Item $f -Force; Ok "apagado $f" }
    }
    $st = Join-Path $BaseDir "status\$Name"
    if (Test-Path $st) { Remove-Item $st -Recurse -Force; Ok "apagado $st (status do Zabbix)" }
    Ok "mantidos (apague na mao se quiser): backups\$Name, logs\$Name, auditoria\$Name, logs-pfsense\$Name, visitantes\$Name, lightsquid\$Name"
    return
}

# ------------------------ sistema operacional -------------------------
# Primeira coisa: identificar o Windows, pra ja dizer se vai ser preciso baixar
# algo. O curl.exe vem de fabrica a partir do build 17134 (Windows 10 1803 e
# Server 2019, build 17763); o Server 2016 (build 14393) e o 2012 R2 nao trazem.
Step 'Sistema operacional'
$CurlDesdeBuild = 17134
$osBuild = [Environment]::OSVersion.Version.Build
$osNome  = 'Windows'
try { $osNome = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption.Trim() } catch {}
$osBits  = if ([Environment]::Is64BitOperatingSystem) { '64 bits' } else { '32 bits' }
$osTemCurl = $osBuild -ge $CurlDesdeBuild
Ok "$osNome (build $osBuild, $osBits) - PowerShell $($PSVersionTable.PSVersion)"
if ($osTemCurl) {
    Ok 'esta versao do Windows ja traz o curl.exe: nada precisa ser baixado.'
} else {
    Warn "esta versao do Windows NAO traz o curl.exe (ele so vem a partir do build ${CurlDesdeBuild}: Windows 10 1803 / Server 2019)."
    Warn 'o instalador vai procurar um curl ja existente; se nao achar, explica e PERGUNTA antes de baixar o curl oficial.'
}

# Em re-execucao sem -FwHost/-User, reaproveita o JSON existente
$existing = $null
if (Test-Path $CfgFile) { $existing = Get-Content $CfgFile -Raw | ConvertFrom-Json }
# Versao do perfil ja instalado: sem o campo SchemaVersion = versao 1 (a primeira).
$oldSchema = 0
if ($existing) { $oldSchema = 1; if ($existing.SchemaVersion) { $oldSchema = [int]$existing.SchemaVersion } }
$upgrading = ($oldSchema -ge 1 -and $oldSchema -lt $SchemaVersion)
# Versao de correcao (mesmo formato de perfil, programa mais novo): atualiza sem perguntar nada.
$oldTool = ''; if ($existing -and $existing.ToolVersion) { $oldTool = [string]$existing.ToolVersion }
$patching = $false
if (-not $upgrading -and $oldSchema -eq $SchemaVersion -and $oldTool) {
    try { $patching = ([version]$oldTool -lt [version]$ToolVersion) } catch { $patching = $false }
}
if ($upgrading) {
    Step "Atualizacao: perfil '$Name' da versao $oldSchema encontrado -> versao $SchemaVersion ($ToolVersion)"
    Ok 'mantidos sem perguntar: firewall, porta, usuario, chave, senha, certificado fixado, horario, retencao e tarefa do backup'
    Ok 'sera feito: copiar os scripts novos, completar o config JSON e perguntar SO o que e novo (logs e relatorio)'
} elseif ($patching) {
    Step "Atualizacao: pfSense-Backup $oldTool -> $ToolVersion (perfil '$Name', mesmo formato: versao $oldSchema)"
    Ok 'mantidos sem perguntar: TODOS os valores do perfil (firewall, portas, horario, retencao, logs, SSH, chaves e senhas)'
    Ok 'sera feito: copiar os scripts novos, recriar as tarefas e testar. Para mudar algum valor, rode de novo depois (ai ele pergunta)'
} elseif ($existing) {
    Ok "perfil '$Name' ja esta na versao $oldSchema - reconfigurando (ENTER mantem cada valor)"
}
# Sem perguntas: atualizacao de formato (so pergunta o que e novo) ou de correcao.
$quiet = $upgrading -or $patching
if (-not $FwHost -and $existing) { $FwHost = $existing.Host }
if (-not $PSBoundParameters.ContainsKey('User')       -and $existing -and $existing.User)     { $User     = $existing.User }
if (-not $PSBoundParameters.ContainsKey('Port')       -and $existing -and $existing.Port)     { $Port     = [int]$existing.Port }
if (-not $PSBoundParameters.ContainsKey('KeepDays')   -and $existing -and $existing.KeepDays) { $KeepDays = [int]$existing.KeepDays }
if (-not $PSBoundParameters.ContainsKey('MinKeep')    -and $existing -and $existing.MinKeep)  { $MinKeep  = [int]$existing.MinKeep }
if (-not $PSBoundParameters.ContainsKey('Time')       -and $existing -and $existing.Time)     { $Time     = [string]$existing.Time }
if (-not $PSBoundParameters.ContainsKey('IncludeRRD') -and $existing) { $IncludeRRD = [bool]$existing.IncludeRRD }
if (-not $PSBoundParameters.ContainsKey('Encrypt')    -and $existing) { $Encrypt    = [bool]$existing.Encrypt }
if (-not $PSBoundParameters.ContainsKey('CopyTo')     -and $existing -and $existing.CopyTo) { $CopyTo = [string]$existing.CopyTo }
if (-not $FwHost) { throw 'Informe -FwHost (IP ou nome do pfSense).' }
if (-not $User)   { throw 'Informe -User (usuario dedicado do pfSense).' }
if ($User -in @('admin', 'root')) {
    throw "Nao use '$User'. Crie um usuario dedicado no grupo $GroupName (veja o README, passo 2)."
}

# Porta da WebGUI: muito pfSense usa porta fora do padrao (8443, 11443...). Se a
# porta nao veio na linha de comando (-Port), pergunta mostrando o padrao entre
# colchetes: 443 num cadastro novo, ou a porta ja salva no perfil. ENTER mantem.
# Com -Port ou -Yes nao pergunta nada (bom para automacao).
if (-not $PSBoundParameters.ContainsKey('Port') -and -not $Yes -and -not $quiet) {
    Write-Host ''
    Write-Host '  PORTA DA WebGUI DO pfSENSE' -ForegroundColor Yellow
    Write-Host '  --------------------------'
    Write-Host '  E o numero depois de ":" no endereco que voce usa para abrir o pfSense'
    Write-Host '  no navegador. Sem numero no endereco, a porta e 443.'
    Write-Host '     https://172.16.10.1        -> 443   (so aperte ENTER)'
    Write-Host '     https://172.16.10.1:11443  -> digite 11443'
    Write-Host '  No pfSense: System > Advanced > Admin Access > TCP port (vazio = 443).'
    while ($true) {
        $r = Read-Host "  Porta HTTPS da WebGUI [$Port]"
        if ([string]::IsNullOrWhiteSpace($r)) { break }
        $n = 0
        if ([int]::TryParse($r.Trim(), [ref]$n) -and $n -ge 1 -and $n -le 65535) { $Port = $n; break }
        Warn 'porta invalida: digite so o numero, de 1 a 65535 (ou ENTER para manter).'
    }
    Ok "porta da WebGUI: $Port"
}

# Agendamento e retencao: mesma ideia da porta. Pergunta o que nao veio na linha
# de comando, mostrando o valor atual entre colchetes (padrao num cadastro novo,
# ou o que ja esta salvo no perfil). ENTER mantem. Com -Yes nao pergunta.
function Read-Valor([string]$Rotulo, [string]$Atual, [scriptblock]$Valido, [string]$Ajuda) {
    while ($true) {
        $r = Read-Host "  $Rotulo [$Atual]"
        if ([string]::IsNullOrWhiteSpace($r)) { return $Atual }
        $r = $r.Trim()
        if (& $Valido $r) { return $r }
        Warn $Ajuda
    }
}
$perguntaAgenda = -not $Yes -and -not $quiet -and -not ($PSBoundParameters.ContainsKey('Time') -and
                  $PSBoundParameters.ContainsKey('KeepDays') -and $PSBoundParameters.ContainsKey('MinKeep'))
if ($perguntaAgenda) {
    Write-Host ''
    Write-Host '  AGENDAMENTO E RETENCAO DOS BACKUPS' -ForegroundColor Yellow
    Write-Host '  ----------------------------------'
    Write-Host '  HORARIO:        hora em que o backup roda todo dia (formato 24h, HH:mm).'
    Write-Host '                  Prefira fora do expediente. Ex.: 02:00, 23:30.'
    Write-Host '  DIAS GUARDADOS: backups mais velhos que isso sao apagados sozinhos.'
    Write-Host '  MINIMO MANTIDO: quantos backups mais recentes NUNCA sao apagados, mesmo que'
    Write-Host '                  sejam mais velhos que os dias acima. Protege se o backup parar'
    Write-Host '                  de funcionar por semanas: os ultimos bons continuam la.'
    Write-Host ''
    if (-not $PSBoundParameters.ContainsKey('Time')) {
        $Time = Read-Valor 'Horario do backup diario (HH:mm)' $Time { param($v) $v -match '^([01]\d|2[0-3]):[0-5]\d$' } `
            'horario invalido: use HH:mm de 00:00 a 23:59 (ex.: 02:00).'
    }
    $n = 0
    if (-not $PSBoundParameters.ContainsKey('KeepDays')) {
        $KeepDays = [int](Read-Valor 'Dias guardados (1 a 3650)' "$KeepDays" { param($v) [int]::TryParse($v, [ref]$n) -and $n -ge 1 -and $n -le 3650 } `
            'valor invalido: digite um numero de 1 a 3650.')
    }
    if (-not $PSBoundParameters.ContainsKey('MinKeep')) {
        $MinKeep = [int](Read-Valor 'Minimo de backups mantidos (1 a 1000)' "$MinKeep" { param($v) [int]::TryParse($v, [ref]$n) -and $n -ge 1 -and $n -le 1000 } `
            'valor invalido: digite um numero de 1 a 1000.')
    }
}
Ok "backup diario as $Time; apaga os com mais de $KeepDays dia(s), mas mantem sempre os $MinKeep mais recentes"

# --------------------- logs e relatorio (versao 2) ---------------------
# Cada valor: o da linha de comando; senao o ja salvo no perfil; senao pergunta
# (so o que e novo) ou usa o padrao.
$reportOn = $true
if ($NoReport) { $reportOn = $false }
elseif ($existing -and $null -ne $existing.Report) { $reportOn = [bool]$existing.Report }

$logsAsked = $false
if ($NoLogs)    { $logsOn = $false }
elseif ($Logs)  { $logsOn = $true }
elseif ($existing -and $null -ne $existing.Logs) { $logsOn = [bool]$existing.Logs }
elseif ($Yes)   { $logsOn = $false }
else {
    Write-Host ''
    Write-Host '  COLETA DE LOGS DO pfSENSE (novo na versao 2)' -ForegroundColor Yellow
    Write-Host '  --------------------------------------------'
    Write-Host '  Guarda neste servidor, organizados por categoria e por dia, os logs do'
    Write-Host '  pfSense: sistema, portal de visitantes (com a planilha de acessos para o'
    Write-Host '  Excel), OpenVPN, IPsec, DHCP, DNS, gateways, firewall, pfBlockerNG,'
    Write-Host '  Suricata, Squid/SquidGuard e, se existir, os relatorios do LightSquid.'
    Write-Host '  Usa o MESMO usuario e a MESMA senha do backup, pela WebGUI (HTTPS).'
    Write-Host "  O usuario precisa estar tambem num grupo de logs ($LogsGroup) - as"
    Write-Host '  instrucoes aparecem a seguir.'
    Write-Host ''
    $ans = Read-Host '  Ativar a coleta de logs? (S/N)'
    $logsOn = ($ans -match '^[sSyY]')
    $logsAsked = $true
}

$srcFinal = $DefaultLogSources
if ($LogSources) { $srcFinal = $LogSources } elseif ($existing -and $existing.LogSources) { $srcFinal = [string]$existing.LogSources }
if (-not $PSBoundParameters.ContainsKey('LogEvery')    -and $existing -and $existing.LogEvery)    { $LogEvery    = [int]$existing.LogEvery }
if (-not $PSBoundParameters.ContainsKey('LogLines')    -and $existing -and $existing.LogLines)    { $LogLines    = [int]$existing.LogLines }
if (-not $PSBoundParameters.ContainsKey('LogKeepDays') -and $existing -and $existing.LogKeepDays) { $LogKeepDays = [int]$existing.LogKeepDays }
if (-not $PSBoundParameters.ContainsKey('LightSquidUrl')  -and $existing -and $existing.LightSquidUrl)  { $LightSquidUrl  = [string]$existing.LightSquidUrl }
if (-not $PSBoundParameters.ContainsKey('LightSquidUser') -and $existing -and $existing.LightSquidUser) { $LightSquidUser = [string]$existing.LightSquidUser }

if ($logsOn -and $logsAsked) {
    $ans = Read-Host '  Este pfSense tem o pacote LightSquid (relatorios de navegacao)? (S/N)'
    if ($ans -match '^[sSyY]') {
        $LightSquidUrl  = Read-Valor 'Endereco do LightSquid' "http://${FwHost}:7445" { param($v) $v -match '^https?://' } 'use http://IP:porta ou https://IP:porta'
        $LightSquidUser = Read-Host '  Usuario do LightSquid (Services > Squid > LightSquid, vazio = sem senha)'
    }
}

# Como os logs chegam: SSH (arquivos completos, chave travada) ou WebGUI (telas).
$transport = 'web'
if ($LogTransport) { $transport = $LogTransport }
elseif ($existing -and $existing.LogTransport) { $transport = [string]$existing.LogTransport }
elseif ($logsOn -and -not $Yes) {
    Write-Host ''
    Write-Host '  COMO BUSCAR OS LOGS' -ForegroundColor Yellow
    Write-Host '  -------------------'
    Write-Host '  1. SSH com chave TRAVADA (recomendado): le os ARQUIVOS de log do pfSense,'
    Write-Host '     completos (inclusive firewall e autenticacao), so os bytes novos, quase sem'
    Write-Host '     peso no pfSense. A chave so funciona deste servidor, sem terminal, e so lista'
    Write-Host '     e le os logs. Nao precisa de privilegio de pacote na WebGUI.'
    Write-Host '  2. WebGUI: le as telas de log. Sem SSH, mas com limite de linhas (o firewall'
    Write-Host '     costuma passar) e pede privilegios que tambem ALTERAM os pacotes.'
    $ans = Read-Host '  Escolha [1]'
    if ($ans -match '^\s*2') { $transport = 'web' } else { $transport = 'ssh' }
}
if (-not $PSBoundParameters.ContainsKey('SshPort')) { $SshPort = 22; if ($existing -and $existing.SshPort) { $SshPort = [int]$existing.SshPort } }
if (-not $SshFrom -and $existing -and $existing.SshFrom) { $SshFrom = [string]$existing.SshFrom }
# No SSH entra tambem a autenticacao (logins na WebGUI/SSH), que a WebGUI nao entrega.
if ($transport -eq 'ssh' -and -not $LogSources -and $srcFinal -eq $DefaultLogSources) { $srcFinal = $DefaultSshSources }
if ($logsOn -and $transport -eq 'ssh') {
    if (-not $PSBoundParameters.ContainsKey('SshPort') -and -not ($existing -and $existing.SshPort) -and -not $Yes) {
        $n = 0
        $SshPort = [int](Read-Valor 'Porta do SSH do pfSense (System > Advanced > Admin Access)' "$SshPort" { param($v) [int]::TryParse($v, [ref]$n) -and $n -ge 1 -and $n -le 65535 } 'porta invalida')
    }
    if (-not $SshFrom) {
        try { $SshFrom = [string](@(Find-NetRoute -RemoteIPAddress $FwHost -ErrorAction Stop | Where-Object { $_.IPAddress })[0].IPAddress) } catch {}
        if (-not $Yes) { $SshFrom = Read-Valor 'IP deste servidor visto pelo pfSense (a chave so vai funcionar dele)' $SshFrom { param($v) $v -match '^\d{1,3}(\.\d{1,3}){3}$' } 'use um IPv4, ex.: 172.16.10.7' }
        if (-not $SshFrom) { throw 'Informe -SshFrom <IP deste servidor> (a chave SSH fica travada nesse IP).' }
    }
    Ok "logs pelo SSH: porta $SshPort, chave travada ao IP $SshFrom"
}

if ($logsOn -and $transport -eq 'web' -and -not $Yes -and ($logsAsked -or $upgrading -or $PSBoundParameters.ContainsKey('Logs'))) {
    Write-Host ''
    Write-Host '  PRE-REQUISITO DOS LOGS NO pfSense' -ForegroundColor Yellow
    Write-Host '  ---------------------------------'
    Write-Host "  1. System > User Manager > Groups > Add:  $LogsGroup  (Scope: Local)"
    Write-Host '     Assigned Privileges > Add, SO os das fontes que voce quer:'
    Write-Host '       WebCfg - Status: Logs: System                 (sistema)'
    Write-Host '       WebCfg - Status: System Logs: Portal Auth     (portal de visitantes)'
    Write-Host '       WebCfg - Status: System Logs: OpenVPN         (openvpn)'
    Write-Host '       WebCfg - Status: System Logs: IPsec VPN       (ipsec)'
    Write-Host '       WebCfg - Status: Logs: DHCP                   (dhcp)'
    Write-Host '       WebCfg - Status: Logs: Resolver               (dns)'
    Write-Host '       WebCfg - Status: Logs: Gateways               (gateways)'
    Write-Host '       WebCfg - Status: Logs: Firewall               (firewall)'
    Write-Host '       WebCfg - Status: DHCP leases                  (dhcp-concessoes)'
    Write-Host '       WebCfg - Firewall: pfBlockerNG                (pfblockerng)'
    Write-Host '       WebCfg - Services: suricata package.          (suricata)'
    Write-Host '       WebCfg - Services: Squid package              (squid e squidguard)'
    Write-Host "  2. Coloque o usuario '$User' TAMBEM nesse grupo (ele continua no de backup)."
    Write-Host '  ATENCAO: os privilegios dos pacotes (pfBlockerNG, Suricata, Squid) tambem'
    Write-Host '  permitem ALTERAR esses pacotes - o pfSense nao tem "so leitura" para eles.'
    Write-Host '  Inclua so os que for coletar. O instalador confere cada um a seguir.'
    Write-Host ''
    $ans = Read-Host "  Ja criou o grupo '$LogsGroup' e colocou o '$User' nele? (S/N)"
    if ($ans -notmatch '^[sSyY]') {
        Warn 'logs ficam DESLIGADOS por enquanto. Quando o grupo estiver pronto, rode de novo com -Logs.'
        $logsOn = $false
    }
}
if ($logsOn) { Ok "coleta de logs: a cada $LogEvery min, guarda $LogKeepDays dias - fontes: $srcFinal" }
else { Ok 'coleta de logs: desligada (ligue depois com -Logs)' }
if ($LightSquidUrl -and $logsOn) { Ok "LightSquid: $LightSquidUrl" }
if ($reportOn) { Ok 'relatorio de auditoria: ligado (auditoria\<Nome>\ a cada backup que muda a configuracao)' }

# ---------------------- 0. pre-requisito no pfSense -------------------
if (-not $Yes -and -not $quiet -and (-not $existing -or $UpdatePassword -or $PSBoundParameters.ContainsKey('User'))) {
    Write-Host ''
    Write-Host '  PRE-REQUISITO NO pfSense (obrigatorio)' -ForegroundColor Yellow
    Write-Host '  ---------------------------------------'
    Write-Host "  1. System > User Manager > Groups > Add"
    Write-Host "       Group name: $GroupName   (Scope: Local)  > Save"
    Write-Host "     Edite o grupo > Assigned Privileges > Add:"
    Write-Host "       SOMENTE  'WebCfg - Diagnostics: Backup & Restore'  > Save"
    Write-Host "       (NAO e 'Services: Auto Config Backup' - esse e outro recurso)"
    Write-Host "  2. System > User Manager > Users > Add"
    Write-Host "       Username: $User   Password: <forte>"
    Write-Host "       Group membership: $GroupName (e nenhum outro)  > Save"
    Write-Host ''
    $ans = Read-Host "  Ja criou o grupo '$GroupName' e o usuario '$User' assim? (S/N)"
    if ($ans -notmatch '^[sSyY]') {
        throw 'Instalacao cancelada. Crie o grupo e o usuario no pfSense e rode de novo.'
    }
}

# ---------------------------- 1. pastas -------------------------------
Step "Estrutura em $BaseDir"
foreach ($d in @($BaseDir, $CfgDir, $SecDir, (Join-Path $BaseDir 'backups'), (Join-Path $BaseDir 'logs'))) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }
}
Ok 'pastas prontas'

# --------------------------- 2. permissoes ----------------------------
# A ACL explicita vai SO na pasta raiz; tudo dentro dela HERDA. Antes isto era um
# unico icacls com /T, que aplicava "/inheritance:r" e "(OI)(CI)" tambem em cada
# arquivo: em arquivo o (OI)(CI) nao vale, o grant falhava (escondido pelo /C /Q)
# e o arquivo ficava SEM permissao nenhuma - nem SYSTEM conseguia ler o script.
# Feito ANTES da copia: assim tambem conserta uma instalacao antiga ja travada
# (o /reset funciona porque o dono dos arquivos, Administradores, sempre pode
# reescrever a ACL).
Step 'Travando permissoes (SYSTEM + Administradores)'
& icacls.exe $BaseDir /inheritance:r /grant:r "${SidSystem}:(OI)(CI)F" "${SidAdmins}:(OI)(CI)F" /C /Q | Out-Null
if ($LASTEXITCODE -ne 0) { throw "icacls falhou ao travar $BaseDir (exit $LASTEXITCODE)." }
& icacls.exe (Join-Path $BaseDir '*') /reset /T /C /Q | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw ("icacls falhou ao aplicar a heranca dentro de $BaseDir (exit $LASTEXITCODE). " +
           "Se a pasta veio de outra instalacao, assuma a posse e rode de novo: takeown /F $BaseDir /R /A /D S  (Windows em ingles: /D Y)")
}
Ok 'pasta acessivel apenas por SYSTEM e Administradores (conteudo herda da pasta)'

# ------------------------ 3. copia do motor ---------------------------
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Definition   # mesmo motivo do motor: nao confiar no $PSScriptRoot
$src = Join-Path $aqui 'Backup-pfSense.ps1'
if ((Resolve-Path $aqui).Path.TrimEnd('\') -ne (Resolve-Path $BaseDir).Path.TrimEnd('\')) {
    if (-not (Test-Path $src)) { throw "Backup-pfSense.ps1 nao encontrado ao lado deste instalador ($src)." }
    Copy-Item $src $Engine -Force
    Copy-Item $PSCommandPath (Join-Path $BaseDir 'Install-pfSenseBackup.ps1') -Force
    foreach ($extra in @('Logs-pfSense.ps1', 'Relatorio-pfSense.ps1')) {
        $e = Join-Path $aqui $extra
        if (Test-Path $e) { Copy-Item $e (Join-Path $BaseDir $extra) -Force }
        else { Warn "$extra nao esta ao lado do instalador - recurso indisponivel" }
    }
    Ok "scripts copiados para $BaseDir"
} else {
    Ok 'rodando de dentro de BaseDir, nada a copiar'
}
if (-not (Test-Path $Engine)) { throw "motor nao encontrado em $Engine." }
if ($logsOn -and -not (Test-Path $LogsEngine)) { Warn "Logs-pfSense.ps1 nao encontrado em $BaseDir - coleta de logs desligada."; $logsOn = $false }

# ------------------------------ curl.exe ------------------------------
# Verificado ANTES de pedir senha: sem curl nada funciona. Windows 10 1803+ e
# Server 2019+ ja trazem o curl.exe; Server 2016/2012 R2 nao. Nesse caso o
# instalador oferece baixar o curl OFICIAL (curl.se) - explicando o que, de onde,
# por que e onde fica - e so baixa se a pessoa concordar (ou com -Yes).
Step 'curl.exe'
$curlSys = Join-Path $env:SystemRoot 'System32\curl.exe'
$curlBin = Join-Path $BaseDir 'bin\curl.exe'
if ($CurlPath -and -not (Test-Path $CurlPath)) { throw "-CurlPath informado, mas o arquivo nao existe: $CurlPath" }
$candidatos = @()
if ($CurlPath) { $candidatos += $CurlPath }
elseif ($existing -and $existing.CurlPath) { $candidatos += [string]$existing.CurlPath }
$candidatos += @($curlSys, $curlBin)
$noPath = Get-Command curl.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($noPath) { $candidatos += $noPath.Path }
$curl = $null
foreach ($c in $candidatos) { if ($c -and (Test-Path $c)) { $curl = $c; break } }

if (-not $curl) {
    $pacote  = if ([Environment]::Is64BitOperatingSystem) { 'win64-mingw' } else { 'win32-mingw' }
    $urlCurl = "https://curl.se/windows/latest.cgi?p=$pacote.zip"
    $manual  = ("Para colocar o curl na mao:`n" +
                "    1. Num PC com internet, baixe o curl oficial para Windows: https://curl.se/windows/`n" +
                "    2. Do ZIP, copie o arquivo bin\curl.exe para $curlBin`n" +
                "    3. Rode este instalador de novo (ou informe -CurlPath <caminho do curl.exe>).")
    Write-Host ''
    Write-Host '  O curl.exe NAO foi encontrado neste servidor' -ForegroundColor Yellow
    Write-Host '  ---------------------------------------------'
    Write-Host '  O QUE E:     o curl, ferramenta de linha de comando open source (https://curl.se),'
    Write-Host '               a mesma que ja vem no Windows 10 1803+ e no Server 2019+.'
    Write-Host '  POR QUE:     o backup usa o curl para entrar na WebGUI do pfSense e baixar o'
    if ($osTemCurl) {
        Write-Host "               config.xml. Este $osNome (build $osBuild) deveria trazer o curl,"
        Write-Host "               mas ele nao esta em $curlSys (removido?)."
    } else {
        Write-Host "               config.xml. Este $osNome (build $osBuild) nao traz o curl de fabrica."
    }
    Write-Host '  DE ONDE:     site oficial do projeto, por HTTPS (certificado verificado):'
    Write-Host "               $urlCurl"
    Write-Host "  ONDE FICA:   so o arquivo curl.exe, em $curlBin"
    Write-Host '  O QUE NAO E FEITO: nada e instalado no Windows - sem instalador, sem PATH, sem'
    Write-Host '               registro, sem servico. Para remover, basta apagar a pasta bin.'
    Write-Host ''
    if ($Yes) {
        Ok 'download autorizado por -Yes'
    } else {
        $ans = Read-Host '  Baixar o curl oficial agora e colocar nessa pasta? (S/N)'
        if ($ans -notmatch '^[sSyY]') { throw "Instalacao cancelada: o curl e obrigatorio.`n    $manual" }
    }

    $tmpZip = Join-Path $env:TEMP ("curl_" + [guid]::NewGuid().ToString('N') + '.zip')
    try {
        # O Windows PowerShell 5.1 no Server 2016 nao liga o TLS 1.2 sozinho, e o curl.se exige.
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Write-Host "    baixando $urlCurl ..."
        # Sem a barra de progresso: no PS 5.1 ela deixa o download dezenas de vezes mais lento.
        $progAntes = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
        try { Invoke-WebRequest -Uri $urlCurl -OutFile $tmpZip -UseBasicParsing }
        catch { throw "nao consegui baixar o curl ($($_.Exception.Message)). O servidor tem acesso a internet / proxy?`n    $manual" }
        finally { $ProgressPreference = $progAntes }

        # Extrai SO o bin\curl.exe do ZIP (sem Expand-Archive: nao existe no PowerShell 4).
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($tmpZip)
        try {
            $entrada = $zip.Entries | Where-Object { $_.FullName -match '(^|/)bin/curl\.exe$' } | Select-Object -First 1
            if (-not $entrada) { throw "o ZIP baixado nao tem bin/curl.exe (o site mudou o formato?).`n    $manual" }
            $pastaBin = Split-Path $curlBin -Parent
            if (-not (Test-Path $pastaBin)) { New-Item -ItemType Directory -Force $pastaBin | Out-Null }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entrada, $curlBin, $true)
            Ok "extraido do ZIP: $($entrada.FullName)"
        } finally { $zip.Dispose() }
        $hashCurl = (Get-FileHash $curlBin -Algorithm SHA256).Hash
        Ok "curl colocado em $curlBin"
        Ok "SHA-256 do curl.exe: $hashCurl (anote, se quiser auditar depois)"
    } finally {
        Remove-Item $tmpZip -Force -ErrorAction SilentlyContinue
    }
    $curl = $curlBin
}
$verCurl = [string](& $curl --version | Select-Object -First 1)
$mv = [regex]::Match($verCurl, '^curl (\d+)\.(\d+)')
if (-not $mv.Success) { throw "$curl nao parece ser o curl (saida de --version: $verCurl)." }
if ([version]('{0}.{1}' -f $mv.Groups[1].Value, $mv.Groups[2].Value) -lt [version]'7.44') {
    throw "$curl e o curl $($mv.Groups[1].Value).$($mv.Groups[2].Value): antigo demais (precisa 7.44+ para fixar o certificado). Baixe o atual em https://curl.se/windows/."
}
Ok "$curl  ($(($verCurl -split ' ')[0..1] -join ' '))"
# So grava no JSON se nao for o do Windows; assim o motor acha o mesmo curl.
$curlSalvar = if ($curl -ieq $curlSys) { '' } else { $curl }

# ----------------------- OpenSSH (logs pelo SSH) ----------------------
# Server 2019+ / Windows 10 1809+ trazem o cliente OpenSSH (recurso opcional);
# o Server 2016 nao. Mesma ideia do curl: explica e so baixa com autorizacao.
$sshExe = $null; $sshSalvar = ''
if ($logsOn -and $transport -eq 'ssh') {
    Step 'OpenSSH (cliente)'
    $sshSys = Join-Path $env:SystemRoot 'System32\OpenSSH\ssh.exe'
    $sshBin = Join-Path $BaseDir 'bin\OpenSSH\ssh.exe'
    foreach ($c in @(([string](Get-Existing 'SshPath' '')), $sshSys, $sshBin)) { if ($c -and (Test-Path $c)) { $sshExe = $c; break } }
    if (-not $sshExe) {
        $arqZip = if ([Environment]::Is64BitOperatingSystem) { 'OpenSSH-Win64.zip' } else { 'OpenSSH-Win32.zip' }
        $urlSsh = "https://github.com/PowerShell/Win32-OpenSSH/releases/latest/download/$arqZip"
        Write-Host ''
        Write-Host '  O cliente OpenSSH NAO foi encontrado neste servidor' -ForegroundColor Yellow
        Write-Host '  ---------------------------------------------------'
        Write-Host '  O QUE E:     o OpenSSH oficial da Microsoft para Windows (o mesmo que vem no'
        Write-Host '               Windows 10/11 e no Server 2019+), projeto PowerShell/Win32-OpenSSH.'
        Write-Host '  POR QUE:     a coleta de logs le os arquivos de log do pfSense por SSH,'
        Write-Host '               criptografado, com uma chave travada so para isso.'
        Write-Host "  DE ONDE:     $urlSsh"
        Write-Host "  ONDE FICA:   so a pasta $(Split-Path $sshBin -Parent)"
        Write-Host '  O QUE NAO E FEITO: nao instala servico, nao abre porta, nao mexe no PATH.'
        Write-Host '               Para remover, basta apagar a pasta.'
        Write-Host ''
        $ok_ = $Yes
        if (-not $Yes) { $ok_ = ((Read-Host '  Baixar o OpenSSH oficial agora e colocar nessa pasta? (S/N)') -match '^[sSyY]') }
        if (-not $ok_) { throw 'Instalacao cancelada: o modo SSH precisa do OpenSSH. Rode de novo com -LogTransport web para usar a WebGUI.' }
        $tmpZip = Join-Path $env:TEMP ("openssh_" + [guid]::NewGuid().ToString('N') + '.zip')
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            Write-Host "    baixando $urlSsh ..."
            $progAntes = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
            try { Invoke-WebRequest -Uri $urlSsh -OutFile $tmpZip -UseBasicParsing }
            catch { throw "nao consegui baixar o OpenSSH ($($_.Exception.Message)). Copie a pasta OpenSSH-Win64 do ZIP para $(Split-Path $sshBin -Parent) e rode de novo." }
            finally { $ProgressPreference = $progAntes }
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $zip = [IO.Compression.ZipFile]::OpenRead($tmpZip)
            try {
                $pasta = Split-Path $sshBin -Parent
                if (-not (Test-Path $pasta)) { New-Item -ItemType Directory -Force $pasta | Out-Null }
                foreach ($en in $zip.Entries) {
                    if (-not $en.Name) { continue }   # pasta
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($en, (Join-Path $pasta $en.Name), $true)
                }
            } finally { $zip.Dispose() }
        } finally { Remove-Item $tmpZip -Force -ErrorAction SilentlyContinue }
        if (-not (Test-Path $sshBin)) { throw "o ZIP do OpenSSH nao trouxe o ssh.exe (o formato mudou?)." }
        Ok "OpenSSH colocado em $(Split-Path $sshBin -Parent)"
        Ok "SHA-256 do ssh.exe: $((Get-FileHash $sshBin -Algorithm SHA256).Hash)"
        $sshExe = $sshBin
    }
    $sshDir = Split-Path $sshExe -Parent
    $keygen = Join-Path $sshDir 'ssh-keygen.exe'; $keyscan = Join-Path $sshDir 'ssh-keyscan.exe'
    foreach ($x in @($keygen, $keyscan)) { if (-not (Test-Path $x)) { throw "$x nao encontrado (OpenSSH incompleto)." } }
    Ok "$sshExe ($(@(Invoke-NativeQuiet $sshExe @('-V') -MergeStderr) | Select-Object -First 1))"
    if ($sshExe -ine $sshSys) { $sshSalvar = $sshExe }
}

# ------------------------ 4. chave e senhas ---------------------------
Step 'Chave e senha'
if (-not (Test-Path $KeyFile)) {
    $k = New-Object byte[] 32
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($k); $rng.Dispose()
    Set-Content -Path $KeyFile -Value $k -Encoding Byte
    Ok "chave AES gerada: $KeyFile"
} else {
    Ok 'chave ja existia, mantida'
}
$key = [byte[]](Get-Content $KeyFile -Encoding Byte)

if ($UpdatePassword -or -not (Test-Path $PassFile)) {
    $s = Read-ConfirmedSecret "Senha do pfSense para o usuario '$User'"
    Save-Secret $s $PassFile $key
    Ok "senha gravada cifrada: $PassFile"
} else {
    Ok 'senha ja existia, mantida (use -UpdatePassword para trocar)'
}

if ($Encrypt) {
    if ($UpdatePassword -or -not (Test-Path $EncFile)) {
        Warn 'senha de CRIPTOGRAFIA do backup: guarde-a fora deste servidor, sem ela o backup nao restaura.'
        $s = Read-ConfirmedSecret 'Senha de criptografia do backup'
        Save-Secret $s $EncFile $key
        Ok "senha de criptografia gravada: $EncFile"
    } else {
        Ok 'senha de criptografia ja existia, mantida'
    }
}

if ($logsOn -and $LightSquidUrl -and $LightSquidUser) {
    if ($UpdateLightSquidPassword -or -not (Test-Path $LsPassFile)) {
        $s = Read-ConfirmedSecret "Senha do LightSquid para o usuario '$LightSquidUser'"
        Save-Secret $s $LsPassFile $key
        Ok "senha do LightSquid gravada cifrada: $LsPassFile"
    } else { Ok 'senha do LightSquid ja existia, mantida (use -UpdateLightSquidPassword para trocar)' }
}

# ------------------ 5. porta + certificado (pinning) ------------------
Step "Testando ${FwHost}:$Port"
$tcp = New-Object Net.Sockets.TcpClient
try {
    $ar = $tcp.BeginConnect($FwHost, $Port, $null, $null)
    if ($ar.AsyncWaitHandle.WaitOne(5000) -and $tcp.Connected) { Ok 'porta aberta' }
    else {
        Warn "sem resposta em ${FwHost}:$Port - confira IP, porta da WebGUI e regras do firewall."
        Warn "se a WebGUI usa outra porta, rode de novo com -Port <porta> (ex.: -Port 10443)."
    }
} catch { Warn "falha ao conectar: $($_.Exception.Message)" }
finally { $tcp.Close() }

Step 'Certificado da WebGUI (pinning)'
$pin = [string](Get-Existing 'PubKeyPin' '')
$wc = $null
try { $wc = Get-WebGuiCert $FwHost $Port }
catch { Warn "nao consegui ler o certificado: $($_.Exception.Message)" }
if ($wc) {
    Ok "titular: $($wc.Subject)  (valido ate $($wc.NotAfter.ToString('dd/MM/yyyy')))"
    Ok "SHA-256: $($wc.Sha256)"
    if (-not $pin) {
        if (-not $Yes) {
            Write-Host "    Confira essa impressao digital SHA-256 com a que o navegador mostra ao abrir"
            Write-Host "    https://${FwHost}:$Port a partir da mesma rede (cadeado > certificado > detalhes)."
            $ans = Read-Host '    A impressao digital confere? (S/N)'
            if ($ans -notmatch '^[sSyY]') { throw 'Instalacao cancelada: certificado nao confirmado.' }
        }
        $pin = $wc.Pin
        Ok "chave do certificado fixada: $pin"
    } elseif ($pin -ne $wc.Pin) {
        if (-not $TrustNewCert) {
            throw ("A chave do certificado do pfSense MUDOU desde o cadastro.`n" +
                   "    fixada: $pin`n    agora:  $($wc.Pin)`n" +
                   "    Se a troca foi legitima (certificado da WebGUI renovado), confira a impressao digital acima " +
                   "e rode de novo com -TrustNewCert. Se nao foi, alguem pode estar se passando pelo firewall.")
        }
        $pin = $wc.Pin
        Ok "nova chave aceita (-TrustNewCert): $pin"
    } else {
        Ok 'chave igual a fixada no cadastro'
    }
} elseif ($pin) {
    Warn 'mantida a chave fixada anteriormente.'
} else {
    Warn 'perfil fica SEM pinning: rode o instalador de novo com o pfSense acessivel.'
}

# ------------- 5b. chave SSH e chave do pfSense (logs pelo SSH) -------------
$linhaAntiga = ''; $chaveIgual = $false
if ($logsOn -and $transport -eq 'ssh') {
    Step 'Chave SSH deste servidor'
    if (-not (Test-Path $SshKeyFile)) {
        # -N '""': senha vazia (no PS 5.1 um "" sozinho some da linha de comando).
        & $keygen -q -t ed25519 -N '""' -C "pfSense-Backup-$Name@$env:COMPUTERNAME" -f $SshKeyFile | Out-Null
        if (-not (Test-Path $SshKeyFile)) { throw 'ssh-keygen nao gerou a chave.' }
        Ok "chave gerada: $SshKeyFile"
    } else { Ok 'chave ja existia, mantida' }
    # O OpenSSH do Windows recusa chave privada que outros usuarios possam ler: dono = Administradores.
    $ErrorActionPreference = 'Continue'; & icacls.exe $SshKeyFile /setowner $SidAdmins /C /Q 2>&1 | Out-Null; $ErrorActionPreference = 'Stop'

    Step "Chave SSH do pfSense (fixada como o certificado) - ${FwHost}:$SshPort"
    $scan = Get-SshHostKey $keyscan $sshExe $FwHost $SshPort $User $SshKeyFile $SecDir
    if (-not $scan) { throw "o pfSense nao respondeu ao SSH em ${FwHost}:$SshPort (SSH ligado? porta certa? regra liberando este servidor?)." }
    $tmpKh = Join-Path $SecDir ("kh_" + [guid]::NewGuid().ToString('N'))
    Set-Content -Path $tmpKh -Value $scan -Encoding ASCII
    $fpSsh = ((& $keygen -lf $tmpKh) -join ' ')
    $novo = ($scan -split '\s+')[2]
    if (Test-Path $KnownHosts) {
        $antigo = ((Get-Content $KnownHosts -Raw) -split '\s+')[2]
        if ($antigo -ne $novo -and -not $TrustNewSshKey) {
            Remove-Item $tmpKh -Force
            throw ("A chave SSH do pfSense MUDOU desde o cadastro.`n    agora: $fpSsh`n" +
                   "    Se o pfSense foi reinstalado, confira e rode de novo com -TrustNewSshKey. Se nao foi, alguem pode estar se passando pelo firewall.")
        }
        Ok 'chave do pfSense igual a fixada'
    } else {
        Ok "impressao digital: $fpSsh"
        if (-not $Yes) {
            Write-Host '    Confira no pfSense (Diagnostics > Command Prompt, ou console):'
            Write-Host '        ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub'
            $ans = Read-Host '    A impressao digital confere? (S/N)'
            if ($ans -notmatch '^[sSyY]') { Remove-Item $tmpKh -Force; throw 'Instalacao cancelada: chave SSH do pfSense nao confirmada.' }
        }
    }
    Move-Item $tmpKh $KnownHosts -Force
    Ok "chave do pfSense fixada: $KnownHosts"

    $linha = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $LogsEngine -Name $Name -BaseDir $BaseDir -PrintKeyFor "$SshKeyFile.pub" -KeyFrom $SshFrom) -join ''
    if ($linha -notmatch '^restrict,from=') { throw "nao consegui montar a linha da chave: $linha" }
    $linhaAntiga = ''
    if (Test-Path $KeyLineFile) { $linhaAntiga = ([string](Get-Content $KeyLineFile -Raw)).Trim() }
    Set-Content -Path $KeyLineFile -Value $linha -Encoding ASCII
    $chaveIgual = ($linhaAntiga -and $linhaAntiga -eq $linha.Trim() -and $existing -and [string]$existing.LogTransport -eq 'ssh')
}
if ($logsOn -and $transport -eq 'ssh' -and $chaveIgual) {
    Ok 'linha da chave no pfSense: nao mudou nesta versao, nada a fazer no pfSense'
} elseif ($logsOn -and $transport -eq 'ssh') {
    if ($linhaAntiga) {
        Write-Host ''
        Write-Host '  ATENCAO: A LINHA DA CHAVE MUDOU NESTA VERSAO' -ForegroundColor Red
        Write-Host '  Troque a linha antiga pela nova no pfSense (passo 1 abaixo). Ate trocar,'
        Write-Host '  a verificacao dos logs falha - o backup continua normal.'
    }
    Write-Host ''
    Write-Host '  PRE-REQUISITO DOS LOGS PELO SSH NO pfSense' -ForegroundColor Yellow
    Write-Host '  -----------------------------------------'
    Write-Host "  1. System > User Manager > Users > '$User' > Edit:"
    Write-Host "       Authorized SSH Keys: cole a linha INTEIRA do arquivo"
    Write-Host "           $KeyLineFile"
    Write-Host '       (abra no Bloco de Notas, Ctrl+A, Ctrl+C. E uma linha so, comeca com restrict,from=)'
    Write-Host "       Effective Privileges > Add: 'User - System: Shell account access'"
    Write-Host '       (a chave e travada: so lista e le os logs, mesmo com esse privilegio)'
    Write-Host '  2. Deixe os logs legiveis pelo grupo do usuario: rode no pfSense, a cada 10 min'
    Write-Host '     (cron), o script pfsense\pfsense-backup-permissoes.sh deste repositorio.'
    Write-Host '     Passo a passo em docs\logs.md (secao "Modo SSH").'
    Write-Host '  3. Recomendado: SSH so com chave (System > Advanced > Admin Access > SSHd Key Only).'
    Write-Host '     Sem isso, a SENHA do usuario de backup tambem abre um terminal no pfSense.'
    Write-Host ''
    if (-not $Yes) {
        $ans = Read-Host '  Ja fez os passos 1 e 2? (S/N - com N a tarefa de logs fica criada e passa a funcionar quando fizer)'
        if ($ans -notmatch '^[sSyY]') { Warn 'sem os passos no pfSense a verificacao abaixo vai falhar; rode o instalador de novo depois.' }
    }
}

# --------------------------- 6. config JSON ---------------------------
Step 'Gravando configuracao'
$cfg = [ordered]@{
    Name           = $Name
    Host           = $FwHost
    Port           = $Port
    User           = $User
    Time           = $Time
    KeepDays       = $KeepDays
    MinKeep        = $MinKeep
    IncludeRRD     = [bool]$IncludeRRD
    Encrypt        = [bool]$Encrypt
    CopyTo         = [string]$CopyTo
    PubKeyPin      = $pin
    ConnectTimeout = [int](Get-Existing 'ConnectTimeout' 15)
    MaxTime        = [int](Get-Existing 'MaxTime' 300)
    Retries        = [int](Get-Existing 'Retries' 3)
    RetryDelay     = [int](Get-Existing 'RetryDelay' 60)
    CurlPath       = [string]$curlSalvar
    SchemaVersion  = $SchemaVersion
    ToolVersion    = $ToolVersion
    Report         = [bool]$reportOn
    Logs           = [bool]$logsOn
    LogSources     = [string]$srcFinal
    LogEvery       = $LogEvery
    LogLines       = $LogLines
    LogKeepDays    = $LogKeepDays
    LogMaxTime     = [int](Get-Existing 'LogMaxTime' 600)
    LightSquidUrl  = [string]$LightSquidUrl
    LightSquidUser = [string]$LightSquidUser
    LogTransport   = [string]$transport
    SshPort        = $SshPort
    SshUser        = [string]$User
    SshFrom        = [string]$SshFrom
    SshPath        = [string]$sshSalvar
}
New-Object psobject -Property $cfg | ConvertTo-Json | Set-Content -Path $CfgFile -Encoding ASCII
Ok $CfgFile
if ($CopyTo) {
    Ok "copia externa: $CopyTo\$Name"
    Warn "a tarefa roda como SYSTEM e acessa '$CopyTo' como a conta do computador ($env:USERDOMAIN\$env:COMPUTERNAME`$) - de permissao de escrita a ela no compartilhamento."
    if (-not $Encrypt) { Warn 'copia externa SEM -Encrypt: o config.xml tem hashes de senha e chaves de VPN. Recomendado usar -Encrypt.' }
}

# ------------------------ 7. origem de eventos ------------------------
Step 'Log de eventos'
try {
    if (-not [Diagnostics.EventLog]::SourceExists($EventSource)) {
        New-EventLog -LogName Application -Source $EventSource
        Ok "origem '$EventSource' registrada (IDs 1000 = OK, 1001 = erro, 1002 = copia externa falhou)"
    } else { Ok "origem '$EventSource' ja existia" }
} catch { Warn "nao consegui registrar a origem de eventos: $($_.Exception.Message)" }

# ---------------- 8. verificacao do usuario no pfSense ----------------
if ($NoTest) {
    Warn 'verificacao do usuario PULADA (-NoTest). A tarefa sera criada sem validar.'
} else {
    Step "Verificando o usuario '$User' no pfSense"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Engine -Name $Name -BaseDir $BaseDir -CheckOnly
    if ($LASTEXITCODE -ne 0) {
        throw ("Verificacao REPROVADA - a tarefa NAO foi criada. Corrija conforme a mensagem acima " +
               "(grupo $GroupName so com 'WebCfg - Diagnostics: Backup & Restore') e rode de novo " +
               "(use -UpdatePassword se o erro foi de senha).")
    }
    Ok 'usuario correto: acessa o backup e nada alem disso'
}

# ------------- 8b. verificacao dos privilegios de logs ----------------
# Exit do Logs-pfSense.ps1 -CheckOnly: 0 = tudo OK, 2 = falta privilegio de
# alguma fonte (coleta o resto), 1 = erro (login, privilegio DEMAIS, certificado).
if ($logsOn -and -not $NoTest) {
    Step "Verificando os privilegios de logs do usuario '$User'"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $LogsEngine -Name $Name -BaseDir $BaseDir -CheckOnly
    $rcLogs = $LASTEXITCODE
    if ($rcLogs -eq 0) { Ok 'usuario le todas as fontes pedidas e continua sem acesso administrativo' }
    elseif ($rcLogs -eq 2) {
        if ($transport -eq 'ssh') { Warn 'algumas fontes nao foram achadas (linhas FALTA acima): pacote nao instalado ou o script de permissoes ainda nao rodou no pfSense. A coleta segue com as outras.' }
        else { Warn "faltam privilegios para algumas fontes (linhas FALTA acima). A coleta segue com as outras; inclua os privilegios no grupo $LogsGroup ou tire a fonte com -LogSources." }
    }
    else {
        Warn 'verificacao dos logs REPROVADA (veja a mensagem acima). A tarefa de logs NAO sera criada; o backup segue normal.'
        $logsOn = $false
    }
}

# ------------------------ 9. tarefa agendada --------------------------
Step "Tarefa agendada '$TaskName' (diaria $Time, SYSTEM)"
$tr = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Engine -Name $Name -BaseDir $BaseDir"
& schtasks.exe /Create /F /TN $TaskName /RU SYSTEM /RL HIGHEST /SC DAILY /ST $Time /TR $tr | Out-Null
if ($LASTEXITCODE -ne 0) { throw "schtasks falhou ao criar a tarefa (exit $LASTEXITCODE)." }
Ok 'tarefa criada/atualizada'

if ($logsOn) {
    Step "Tarefa agendada '$LogsTaskName' (a cada $LogEvery min, SYSTEM)"
    $trl = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $LogsEngine -Name $Name -BaseDir $BaseDir"
    & schtasks.exe /Create /F /TN $LogsTaskName /RU SYSTEM /RL HIGHEST /SC MINUTE /MO $LogEvery /TR $trl | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "schtasks falhou ao criar a tarefa de logs (exit $LASTEXITCODE)." }
    Ok 'tarefa de logs criada/atualizada'
} else {
    $ErrorActionPreference = 'Continue'
    & schtasks.exe /Delete /TN $LogsTaskName /F 2>&1 | Out-Null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0) { Ok "tarefa '$LogsTaskName' removida (logs desligados)" }
}

# -------------------------- 10. teste real ----------------------------
if ($NoTest) {
    Warn 'backup de teste pulado (-NoTest).'
} else {
    Step 'Rodando backup de teste'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Engine -Name $Name -BaseDir $BaseDir
    if ($LASTEXITCODE -eq 0) { Ok 'backup de teste OK' }
    else { Warn "backup de teste FALHOU - veja $(Join-Path $BaseDir "logs\$Name\$Name.log") e a secao Problemas do README." }
    if ($reportOn -and (Test-Path $ReportEngine)) {
        Step 'Relatorio de auditoria'
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ReportEngine -Name $Name -BaseDir $BaseDir -Force
        if ($LASTEXITCODE -eq 0) { Ok "relatorio em $(Join-Path $BaseDir "auditoria\$Name\ultimo.html")" }
        else { Warn 'relatorio de auditoria falhou (o backup nao e afetado).' }
    }
    if ($logsOn) {
        Step 'Primeira coleta de logs (pode levar alguns minutos)'
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $LogsEngine -Name $Name -BaseDir $BaseDir
        if ($LASTEXITCODE -eq 0) { Ok "logs em $(Join-Path $BaseDir "logs-pfsense\$Name")" }
        else { Warn "primeira coleta de logs FALHOU - veja $(Join-Path $BaseDir "logs\$Name\$Name-logs.log")." }
    }
}

Write-Host ''
Write-Host "Resumo do perfil '$Name':" -ForegroundColor Cyan
Write-Host "    firewall:      https://${FwHost}:$Port  (usuario $User)"
Write-Host "    agendamento:   todo dia as $Time (tarefa '$TaskName', como SYSTEM)"
Write-Host "    retencao:      $KeepDays dia(s), mantendo sempre os $MinKeep mais recentes"
Write-Host "    backups:       $(Join-Path $BaseDir "backups\$Name")"
Write-Host "    log:           $(Join-Path $BaseDir "logs\$Name\$Name.log")"
Write-Host "    Zabbix:        $(Join-Path $BaseDir "status\$Name")\  (status.txt, ultimo-ok.txt, mensagem.txt)"
Write-Host "    versao:        pfSense-Backup $ToolVersion (perfil versao $SchemaVersion$(if ($upgrading) { ", atualizado da versao $oldSchema" }))"
if ($reportOn) { Write-Host "    auditoria:     $(Join-Path $BaseDir "auditoria\$Name")\ultimo.html" }
if ($logsOn) {
    Write-Host "    logs:          $(Join-Path $BaseDir "logs-pfsense\$Name") (a cada $LogEvery min, tarefa '$LogsTaskName')"
    Write-Host "    visitantes:    $(Join-Path $BaseDir "visitantes\$Name") (planilhas mensais do portal)"
    if ($LightSquidUrl) { Write-Host "    lightsquid:    $(Join-Path $BaseDir "lightsquid\$Name")" }
    Write-Host "    Zabbix logs:   $(Join-Path $BaseDir "status\$Name")\  (logs-status.txt, logs-ultimo-ok.txt, logs-mensagem.txt)"
}
Write-Host "    Para mudar horario/retencao: rode de novo so com -Name $Name e responda as perguntas."
Write-Host ''
Write-Host "Pronto. Para testar como SYSTEM (igual a execucao diaria):" -ForegroundColor Cyan
Write-Host "    schtasks /Run /TN `"$TaskName`""
Write-Host "    Start-Sleep 10; Get-Content $(Join-Path $BaseDir "logs\$Name\$Name.log") -Tail 5"
