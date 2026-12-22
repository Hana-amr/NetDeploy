function Test-Prerequisite {
    # Controleert vóór het deployen of de omgeving klaar is.
    # Geeft per controle een resultaat terug: Check, Passed, Message.
    param(
        [Parameter(Mandatory)] $Config,
        [switch] $NoPull
    )

    function New-CheckResult($Check, $Passed, $Message) {
        [pscustomobject]@{ Check = $Check; Passed = [bool]$Passed; Message = $Message }
    }

    # 1. Docker CLI
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        New-CheckResult 'Docker CLI' $false "Het commando 'docker' werd niet gevonden. Installeer Docker Desktop."
        return
    }
    New-CheckResult 'Docker CLI' $true 'docker gevonden'

    # 2. Docker daemon
    $version = Invoke-Docker -Arguments @('version', '--format', '{{.Server.Version}}')
    if (-not $version.Success) {
        New-CheckResult 'Docker daemon' $false "Docker draait niet. Start Docker Desktop. ($($version.Output))"
        return
    }
    New-CheckResult 'Docker daemon' $true "Docker Engine $($version.Output)"

    # 3. Images (elk image maar één keer controleren)
    $images = @(@($Config.routers.image) + @($Config.hosts.image) | Where-Object { $_ } | Sort-Object -Unique)
    $imagesOk = $true

    foreach ($image in $images) {
        $inspect = Invoke-Docker -Arguments @('image', 'inspect', $image)
        if ($inspect.Success) {
            New-CheckResult 'Images beschikbaar' $true "Image '$image' is aanwezig"
            continue
        }
        if ($NoPull) {
            New-CheckResult 'Images beschikbaar' $false "Image '$image' is niet aanwezig (downloaden uitgeschakeld)."
            $imagesOk = $false
            continue
        }

        Write-Log "Image '$image' wordt gedownload..."
        $pull = Invoke-Docker -Arguments @('pull', $image)
        if ($pull.Success) {
            New-CheckResult 'Images beschikbaar' $true "Image '$image' gedownload"
        }
        else {
            New-CheckResult 'Images beschikbaar' $false "Image '$image' kon niet gedownload worden: $($pull.Output)"
            $imagesOk = $false
        }
    }
    if (-not $imagesOk) { return }

    # 4. NET_ADMIN: een testadres toevoegen lukt enkel met deze capability
    $testImage = $images[0]
    $netAdmin = Invoke-Docker -Arguments @(
        'run', '--rm', '--network', 'none', '--cap-add', 'NET_ADMIN',
        '--entrypoint', 'ip', $testImage, 'addr', 'add', '192.0.2.1/32', 'dev', 'lo'
    )
    if ($netAdmin.Success) {
        New-CheckResult 'NET_ADMIN-rechten' $true 'Containers met NET_ADMIN kunnen netwerkinstellingen wijzigen'
    }
    else {
        New-CheckResult 'NET_ADMIN-rechten' $false "Container met NET_ADMIN kon geen netwerkinstelling wijzigen: $($netAdmin.Output)"
    }

    # 5. Bestaat er al een lab met deze naam?
    $filter = "label=netdeploy.lab=$($Config.name)"
    $containers = Invoke-Docker -Arguments @('ps', '-aq', '--filter', $filter)
    $networks   = Invoke-Docker -Arguments @('network', 'ls', '-q', '--filter', $filter)

    if ($containers.Output -or $networks.Output) {
        New-CheckResult 'Geen bestaand lab' $false "Er bestaat al een lab '$($Config.name)'. Ruim het eerst op."
    }
    else {
        New-CheckResult 'Geen bestaand lab' $true "Geen bestaande resources voor lab '$($Config.name)'"
    }
}