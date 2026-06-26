# Verifica se está sendo executado como Administrador
If (-NOT ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "Este script precisa ser executado como Administrador. Clique com o botão direito e selecione 'Executar como administrador'."
    Pause
    Exit
}

# Função para obter nome de processo
function Get-ProcessName {
    param([int]$ProcessId)

    try {
        return (Get-Process -Id $ProcessId -ErrorAction Stop).ProcessName
    }
    catch {
        return "N/A"
    }
}

# === MENU DE CONFIGURAÇÃO ===
$interval = Read-Host "Digite o intervalo entre atualizações (em segundos, ex: 5)"
if (-not ($interval -as [int])) { $interval = 5 }

$maxTime = Read-Host "Deseja limitar o tempo de execução? (s para sim / enter para rodar infinitamente)"
if ($maxTime -eq 's') {
    $limit = Read-Host "Digite o tempo total de execução em minutos (ex: 1)"
    $limitSeconds = [int]$limit * 60
} else {
    $limitSeconds = $null
}

$useLog = Read-Host "Deseja salvar log em arquivo? (s para sim)"
if ($useLog -eq 's') {
    $logPath = Read-Host "Digite o caminho do log ou pressione Enter para salvar na Área de Trabalho"
    if (-not $logPath) {
        $logPath = "$env:USERPROFILE\Desktop\PortMonitor_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
    }
    New-Item -Path $logPath -ItemType File -Force | Out-Null
    Write-Host "Log será salvo em: $logPath"
}

# Filtro por porta ou processo
$filter = Read-Host "Deseja aplicar filtro? (ex: porta 80 ou nome de processo, ou enter para mostrar tudo)"
$startTime = Get-Date
$runningTime = 0

# === LOOP PRINCIPAL ===
while ($true) {
    Clear-Host

    $now = Get-Date
    $timestamp = $now.ToString("yyyy-MM-dd HH:mm:ss")
    $elapsed = ($now - $startTime).ToString("hh\:mm\:ss")
    Write-Host "Monitoramento de portas - Atualização: $timestamp | Tempo em execução: $elapsed`n"

    # TCP
    $tcp = Get-NetTCPConnection | ForEach-Object {
        [PSCustomObject]@{
            Protocol      = "TCP"
            LocalPort     = $_.LocalPort
            LocalAddress  = $_.LocalAddress
            RemoteAddress = $_.RemoteAddress
            State         = $_.State
            PID           = $_.OwningProcess
            ProcessName   = Get-ProcessName $_.OwningProcess
        }
    }

    # UDP
    $udp = Get-NetUDPEndpoint | ForEach-Object {
        [PSCustomObject]@{
            Protocol      = "UDP"
            LocalPort     = $_.LocalPort
            LocalAddress  = $_.LocalAddress
            RemoteAddress = "-"
            State         = "-"
            PID           = $_.OwningProcess
            ProcessName   = Get-ProcessName $_.OwningProcess
        }
    }

    $all = $tcp + $udp

    # Filtro
    if ($filter) {
        $all = $all | Where-Object {
            ($_.LocalPort -like "*$filter*") -or
            ($_.ProcessName -like "*$filter*")
        }
    }

    # Ordenar e exibir
    $sorted = $all | Sort-Object Protocol, LocalPort
    $sorted | Format-Table -AutoSize

    # Salvar no log, se necessário
    if ($useLog -eq 's') {
        Add-Content $logPath "=== Atualização: $timestamp ==="
        $sorted | Format-Table -AutoSize | Out-String | Add-Content -Path $logPath
        Add-Content $logPath "`n"
    }

    Start-Sleep -Seconds $interval

    # Verifica limite de tempo
    if ($limitSeconds -and ((New-TimeSpan -Start $startTime).TotalSeconds -ge $limitSeconds)) {
        Write-Host "`nTempo de execução atingido. Finalizando script."
        break
    }
}