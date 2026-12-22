# Deployer: maakt Docker-netwerken en (later) containers aan.

function New-DeploymentState {
    # Houdt bij wat er tijdens een run aangemaakt en geconfigureerd werd.
    [pscustomobject]@{
        Networks   = [System.Collections.Generic.List[object]]::new()
        Containers = [System.Collections.Generic.List[object]]::new()
        Routing    = [System.Collections.Generic.List[object]]::new()
    }
}

function New-LabNetwork {
    # Maakt per netwerk uit de configuratie een Docker bridge-netwerk aan.
    param(
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $State
    )

    foreach ($net in $Config.networks) {
        $dockerName = Get-ResourceName -Lab $Config.name -Name $net.name
        $gateway    = Get-DockerGateway $net.subnet

        $arguments = @(
            'network', 'create',
            '--driver', 'bridge',
            '--subnet', $net.subnet,
            '--gateway', $gateway,
            '--label', "netdeploy.lab=$($Config.name)",
            $dockerName
        )

        try {
            $null = Invoke-DockerChecked -Arguments $arguments
            $State.Networks.Add([pscustomobject]@{
                Name = $net.name; DockerName = $dockerName; Subnet = $net.subnet; Passed = $true; Message = 'Aangemaakt'
            })
            Write-Log "Netwerk '$($net.name)' aangemaakt ($($net.subnet))" -Level Success
        }
        catch {
            $State.Networks.Add([pscustomobject]@{
                Name = $net.name; DockerName = $dockerName; Subnet = $net.subnet; Passed = $false; Message = $_.Exception.Message
            })
            Write-Log "Netwerk '$($net.name)' kon niet aangemaakt worden" -Level Error
            throw
        }
    }
}

function New-LabNode {
    # Maakt een router- of hostcontainer aan, verbindt hem met zijn netwerken en start hem.
    param(
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $State,
        [Parameter(Mandatory)] $Node,
        [Parameter(Mandatory)] [ValidateSet('router', 'host')] [string] $Role
    )

    $containerName = Get-ResourceName -Lab $Config.name -Name $Node.name

    # Interfaces: een router heeft er meerdere, een host precies één
    if ($Role -eq 'router') {
        $interfaces = @($Node.interfaces)
    }
    else {
        $interfaces = @([pscustomobject]@{ network = $Node.network; ip = $Node.ip })
    }
    $summary = ($interfaces | ForEach-Object { "$($_.network)=$($_.ip)" }) -join ', '

    $first = $interfaces[0]
    $createArgs = @(
        'create',
        '--name', $containerName,
        '--hostname', $Node.name,
        '--label', "netdeploy.lab=$($Config.name)",
        '--label', "netdeploy.role=$Role",
        '--cap-add', 'NET_ADMIN',
        '--network', (Get-ResourceName -Lab $Config.name -Name $first.network),
        '--ip', $first.ip
    )
    if ($Role -eq 'router') {
        $createArgs += @('--sysctl', 'net.ipv4.ip_forward=1')
    }
    $createArgs += @('--entrypoint', 'tail', $Node.image, '-f', '/dev/null')

    try {
        # 1. Aanmaken met het eerste netwerk
        $null = Invoke-DockerChecked -Arguments $createArgs

        # 2. De andere netwerken verbinden
        foreach ($iface in ($interfaces | Select-Object -Skip 1)) {
            $null = Invoke-DockerChecked -Arguments @(
                'network', 'connect', '--ip', $iface.ip,
                (Get-ResourceName -Lab $Config.name -Name $iface.network),
                $containerName
            )
        }

        # 3. Starten
        $null = Invoke-DockerChecked -Arguments @('start', $containerName)

        $State.Containers.Add([pscustomobject]@{
            Name = $Node.name; Role = $Role; DockerName = $containerName; Interfaces = $summary; Passed = $true; Message = 'Gestart'
        })
        Write-Log "$Role '$($Node.name)' gestart ($summary)" -Level Success
    }
    catch {
        $State.Containers.Add([pscustomobject]@{
            Name = $Node.name; Role = $Role; DockerName = $containerName; Interfaces = $summary; Passed = $false; Message = $_.Exception.Message
        })
        Write-Log "$Role '$($Node.name)' kon niet gestart worden" -Level Error
        throw
    }
}

function Invoke-LabDeployment {
    # Deploymentfase: eerst de netwerken, dan de routers, dan de hosts.
    param(
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $State
    )

    New-LabNetwork -Config $Config -State $State
    foreach ($router in $Config.routers) {
        New-LabNode -Config $Config -State $State -Node $router -Role 'router'
    }
    foreach ($h in $Config.hosts) {
        New-LabNode -Config $Config -State $State -Node $h -Role 'host'
    }
}