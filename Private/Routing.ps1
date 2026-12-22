# Routing: IP-forwarding controleren, default routes aanpassen en statische routes zetten.

function Add-RoutingResult {
    param($State, $Node, $Action, $Passed, $Message)
    $State.Routing.Add([pscustomobject]@{ Node = $Node; Action = $Action; Passed = [bool]$Passed; Message = $Message })
}

function Set-StaticRoute {
    # Zet één route in een container met 'ip route replace'.
    param(
        [Parameter(Mandatory)] $State,
        [Parameter(Mandatory)] [string] $Container,
        [Parameter(Mandatory)] [string] $NodeName,
        [Parameter(Mandatory)] [string] $Destination,
        [Parameter(Mandatory)] [string] $NextHop
    )

    $action = "ip route replace $Destination via $NextHop"
    $result = Invoke-ContainerCommand -Container $Container -Command @('ip', 'route', 'replace', $Destination, 'via', $NextHop)

    if (-not $result.Success) {
        Add-RoutingResult $State $NodeName $action $false $result.Output
        Write-Log "${NodeName}: $action mislukt" -Level Error
        throw "Route zetten mislukt op '$NodeName' ($action): $($result.Output)"
    }
    Add-RoutingResult $State $NodeName $action $true 'OK'
    Write-Log "${NodeName}: $action" -Level Success
}

function Set-LabRouting {
    # Configuratiefase: routers en hosts krijgen hun routes.
    param(
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $State
    )

    foreach ($r in $Config.routers) {
        $container = Get-ResourceName -Lab $Config.name -Name $r.name

        # 1. IP-forwarding moet aan staan (gezet bij het aanmaken met --sysctl)
        $fwd = Invoke-ContainerCommand -Container $container -Command @('cat', '/proc/sys/net/ipv4/ip_forward')
        if (-not $fwd.Success -or $fwd.Output.Trim() -ne '1') {
            Add-RoutingResult $State $r.name 'IP-forwarding controleren' $false "ip_forward is niet 1 ($($fwd.Output))"
            throw "IP-forwarding is niet actief op router '$($r.name)'."
        }
        Add-RoutingResult $State $r.name 'IP-forwarding controleren' $true 'net.ipv4.ip_forward = 1'

        # 2. Default route weg: geen verkeer meer via de Docker-gateway
        $null = Invoke-ContainerCommand -Container $container -Command @('ip', 'route', 'del', 'default')
        Add-RoutingResult $State $r.name 'Default route verwijderd' $true 'Geen route meer via de Docker-gateway'

        # 3. Statische routes uit de JSON
        foreach ($route in @($r.routes | Where-Object { $_ })) {
            Set-StaticRoute -State $State -Container $container -NodeName $r.name -Destination $route.destination -NextHop $route.nextHop
        }
    }

    foreach ($h in $Config.hosts) {
        $container = Get-ResourceName -Lab $Config.name -Name $h.name

        if ($h.gateway) {
            # Default route naar de eigen router
            Set-StaticRoute -State $State -Container $container -NodeName $h.name -Destination 'default' -NextHop $h.gateway
        }
        else {
            # Geen gateway: de host blijft in zijn eigen netwerk
            $null = Invoke-ContainerCommand -Container $container -Command @('ip', 'route', 'del', 'default')
            Add-RoutingResult $State $h.name 'Default route verwijderd' $true 'Host heeft geen gateway'
        }
    }
}