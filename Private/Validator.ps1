# Validator: inhoudelijke controles op de configuratie.
# Elke controle geeft enkel FOUTEN terug (Check + Message).
# Test-NetDeployConfig voegt alles samen tot een lijst geslaagd/mislukt.

function New-ValidationError {
    param([string] $Check, [string] $Message)
    [pscustomobject]@{ Check = $Check; Message = $Message }
}

function Test-NetworkDefinitions {
    # Controleert de netwerken: bestaan ze, geldige namen en subnetten, geen overlap.
    param($Config)

    if (@($Config.networks).Count -eq 0) {
        New-ValidationError 'Netwerken gedefinieerd' "Er zijn geen netwerken gedefinieerd in 'networks'."
    }

    $names = @{}
    $validNetworks = @()

    foreach ($net in $Config.networks) {
        if (-not $net.name) {
            New-ValidationError 'Unieke namen' "Een netwerk (subnet '$($net.subnet)') heeft geen naam."
            continue
        }
        if ($names.ContainsKey($net.name)) {
            New-ValidationError 'Unieke namen' "Netwerknaam '$($net.name)' komt meerdere keren voor."
            continue
        }
        $names[$net.name] = $true

        try {
            $null = ConvertFrom-Cidr $net.subnet
            $validNetworks += $net
        }
        catch {
            New-ValidationError 'Geldige subnetnotatie' "Netwerk '$($net.name)': $($_.Exception.Message)"
        }
    }

    # Elk paar netwerken één keer vergelijken
    for ($i = 0; $i -lt $validNetworks.Count; $i++) {
        for ($j = $i + 1; $j -lt $validNetworks.Count; $j++) {
            $a = $validNetworks[$i]
            $b = $validNetworks[$j]
            if (Test-SubnetOverlap $a.subnet $b.subnet) {
                New-ValidationError 'Overlappende subnetten' "Subnet $($a.subnet) ($($a.name)) overlapt met $($b.subnet) ($($b.name))."
            }
        }
    }
}

function Get-NetworkMap {
    # Opzoektabel: netwerknaam -> @{ Network = het netwerk; Valid = geldig subnet? }
    param($Config)

    $map = @{}
    foreach ($net in $Config.networks) {
        if (-not $net.name -or $map.ContainsKey($net.name)) { continue }

        $valid = $true
        try { $null = ConvertFrom-Cidr $net.subnet } catch { $valid = $false }

        $map[$net.name] = [pscustomobject]@{ Network = $net; Valid = $valid }
    }
    return $map
}

function Get-AddressIssue {
    # Geeft een foutboodschap als het IP niet bruikbaar is in dit netwerk, anders $null.
    param([string] $Ip, $Network)

    if (-not (Test-IPv4Address $Ip)) {
        return "'$Ip' is geen geldig IPv4-adres"
    }

    $subnet = ConvertFrom-Cidr $Network.subnet
    $value  = ConvertTo-IPv4Int $Ip

    if ($value -lt $subnet.Network -or $value -gt $subnet.Broadcast) {
        return "$Ip valt buiten subnet $($Network.subnet) van netwerk '$($Network.name)'"
    }
    if ($value -eq $subnet.Network) {
        return "$Ip is het netwerkadres van $($Network.subnet)"
    }
    if ($value -eq $subnet.Broadcast) {
        return "$Ip is het broadcastadres van $($Network.subnet)"
    }
    if ($Ip -eq (Get-DockerGateway $Network.subnet)) {
        return "$Ip is gereserveerd als Docker-gateway van netwerk '$($Network.name)'"
    }
    return $null
}

function Test-HostDefinitions {
    # Controleert per host: bestaat het netwerk, is het IP bruikbaar in dat netwerk?
    param($Config)

    $networks = Get-NetworkMap -Config $Config

    foreach ($h in $Config.hosts) {
        $name = if ($h.name) { $h.name } else { '<zonder naam>' }

        if (-not $h.network) {
            New-ValidationError 'Verwijzingen naar niet-bestaande netwerken' "Host '$name' heeft geen 'network'."
            continue
        }
        if (-not $networks.ContainsKey($h.network)) {
            New-ValidationError 'Verwijzingen naar niet-bestaande netwerken' "Host '$name' verwijst naar onbestaand netwerk '$($h.network)'."
            continue
        }

        $entry = $networks[$h.network]
        if (-not $entry.Valid) { continue }   # subnetfout werd al gemeld in deel A

        if (-not $h.ip) {
            New-ValidationError 'Hosts binnen hun subnet' "Host '$name' heeft geen 'ip'."
            continue
        }

        $issue = Get-AddressIssue -Ip $h.ip -Network $entry.Network
        if ($issue) {
            New-ValidationError 'Hosts binnen hun subnet' "Host '$name': $issue."
        }
    }
}

function Test-DuplicateIps {
    # Zoekt IP-adressen die door meer dan één host of routerinterface gebruikt worden.
    param($Config)

    $owners = @{}   # IP -> lijst van gebruikers

    function Add-Owner($Ip, $Kind, $Label) {
        if (-not $Ip) { return }
        if (-not $owners.ContainsKey($Ip)) { $owners[$Ip] = @() }
        $owners[$Ip] += [pscustomobject]@{ Kind = $Kind; Label = $Label }
    }

    foreach ($h in $Config.hosts) {
        Add-Owner $h.ip 'host' "host $($h.name)"
    }
    foreach ($r in $Config.routers) {
        foreach ($iface in $r.interfaces) {
            Add-Owner $iface.ip 'router' "router $($r.name) ($($iface.network))"
        }
    }

    foreach ($ip in $owners.Keys) {
        $list = $owners[$ip]
        if ($list.Count -lt 2) { continue }

        $labels = ($list.Label) -join ', '
        $hostCount = @($list | Where-Object Kind -eq 'host').Count

        if ($hostCount -eq 0) {
            New-ValidationError 'Dubbele IP-adressen op routerinterfaces' "IP $ip wordt gebruikt door meerdere routerinterfaces: $labels."
        }
        else {
            New-ValidationError 'Dubbele IP-adressen' "IP $ip wordt meerdere keren gebruikt: $labels."
        }
    }
}

function Test-NodeNames {
    # Routers en hosts moeten een unieke naam hebben (wordt later de containernaam).
    param($Config)

    $seen = @{}
    foreach ($node in @($Config.routers) + @($Config.hosts)) {
        if (-not $node.name) {
            New-ValidationError 'Unieke namen' 'Een router of host heeft geen naam.'
            continue
        }
        if ($seen.ContainsKey($node.name)) {
            New-ValidationError 'Unieke namen' "Naam '$($node.name)' wordt meerdere keren gebruikt (routers en hosts moeten unieke namen hebben)."
            continue
        }
        $seen[$node.name] = $true
    }
}

function Test-RouterDefinitions {
    # Controleert per router: interfaces en statische routes.
    param($Config)

    $networks = Get-NetworkMap -Config $Config

    # Alle IP-adressen in de topologie (om te controleren of een next hop bestaat)
    $allIps = @(@($Config.hosts.ip) + @($Config.routers.interfaces.ip) | Where-Object { $_ })

    foreach ($r in $Config.routers) {
        $name = if ($r.name) { $r.name } else { '<zonder naam>' }

        # --- Interfaces -----------------------------------------------------
        $interfaces = @($r.interfaces | Where-Object { $_ })
        if ($interfaces.Count -eq 0) {
            New-ValidationError 'Ontbrekende interfaceconfiguratie' "Router '$name' heeft geen interfaces."
            continue
        }

        $connected = @()   # subnetten waarop de router rechtstreeks aangesloten is
        $seenNetworks = @{}

        foreach ($iface in $interfaces) {
            if (-not $iface.network -or -not $iface.ip) {
                New-ValidationError 'Ontbrekende interfaceconfiguratie' "Router '$name' heeft een interface zonder 'network' of 'ip'."
                continue
            }
            if (-not $networks.ContainsKey($iface.network)) {
                New-ValidationError 'Router verwijst naar niet-bestaand netwerk' "Router '$name' verwijst naar onbestaand netwerk '$($iface.network)'."
                continue
            }
            if ($seenNetworks.ContainsKey($iface.network)) {
                New-ValidationError 'Ontbrekende interfaceconfiguratie' "Router '$name' heeft meerdere interfaces in netwerk '$($iface.network)'."
                continue
            }
            $seenNetworks[$iface.network] = $true

            $entry = $networks[$iface.network]
            if (-not $entry.Valid) { continue }   # subnetfout werd al gemeld

            $issue = Get-AddressIssue -Ip $iface.ip -Network $entry.Network
            if ($issue) {
                New-ValidationError 'Routerinterface binnen toegewezen subnet' "Router '$name': $issue."
                continue
            }
            $connected += $entry.Network.subnet
        }

        # --- Statische routes -----------------------------------------------
        foreach ($route in @($r.routes | Where-Object { $_ })) {
            $label = "Router '$name', route naar '$($route.destination)'"

            try {
                $null = ConvertFrom-Cidr $route.destination
            }
            catch {
                New-ValidationError 'Geldige subnetnotatie' "${label}: $($_.Exception.Message)"
            }

            if (-not (Test-IPv4Address $route.nextHop)) {
                New-ValidationError 'Routes naar onbestaande next hops' "${label}: next hop '$($route.nextHop)' is geen geldig IPv4-adres."
                continue
            }
            if ($route.nextHop -notin $allIps) {
                New-ValidationError 'Routes naar onbestaande next hops' "${label}: next hop $($route.nextHop) bestaat niet in de topologie."
                continue
            }

            $direct = @($connected | Where-Object { Test-IpInSubnet $route.nextHop $_ })
            if ($direct.Count -eq 0) {
                New-ValidationError 'Routes naar onbestaande next hops' "${label}: next hop $($route.nextHop) ligt niet in een netwerk waarop de router rechtstreeks aangesloten is."
            }
        }
    }
}

function Test-HostGateways {
    # De gateway van een host moet een routerinterface in het subnet van die host zijn.
    param($Config)

    $networks  = Get-NetworkMap -Config $Config
    $routerIps = @($Config.routers.interfaces.ip | Where-Object { $_ })

    foreach ($h in $Config.hosts) {
        if (-not $h.gateway) { continue }   # een host zonder gateway mag
        if (-not $h.network -or -not $networks.ContainsKey($h.network)) { continue }
        if (-not $networks[$h.network].Valid) { continue }

        $subnet = $networks[$h.network].Network.subnet

        if (-not (Test-IPv4Address $h.gateway)) {
            New-ValidationError 'Host-gateway geldig' "Host '$($h.name)': gateway '$($h.gateway)' is geen geldig IPv4-adres."
        }
        elseif (-not (Test-IpInSubnet $h.gateway $subnet)) {
            New-ValidationError 'Host-gateway geldig' "Host '$($h.name)': gateway $($h.gateway) ligt niet in het subnet van de host ($subnet)."
        }
        elseif ($h.gateway -notin $routerIps) {
            New-ValidationError 'Host-gateway geldig' "Host '$($h.name)': gateway $($h.gateway) is geen IP-adres van een routerinterface."
        }
    }
}

function Test-TestDefinitions {
    # Controleert de connectiviteitstesten: bestaan bron en doel, is de verwachting geldig?
    param($Config)

    $nodeNames = @(@($Config.routers.name) + @($Config.hosts.name) | Where-Object { $_ })

    foreach ($t in $Config.tests) {
        $label = "Test '$($t.source) -> $(if ($t.target) { $t.target } else { $t.targetIp })'"

        if (-not $t.source -or $t.source -notin $nodeNames) {
            New-ValidationError 'Connectiviteitstesten geldig' "${label}: bron '$($t.source)' bestaat niet."
        }
        if (-not $t.target -and -not $t.targetIp) {
            New-ValidationError 'Connectiviteitstesten geldig' "${label}: geef een 'target' of een 'targetIp' op."
        }
        if ($t.target -and $t.target -notin $nodeNames) {
            New-ValidationError 'Connectiviteitstesten geldig' "${label}: doel '$($t.target)' bestaat niet."
        }
        if ($t.targetIp -and -not (Test-IPv4Address $t.targetIp)) {
            New-ValidationError 'Connectiviteitstesten geldig' "${label}: targetIp '$($t.targetIp)' is geen geldig IPv4-adres."
        }
        if ($t.expect -notin @('reachable', 'unreachable')) {
            New-ValidationError 'Connectiviteitstesten geldig' "${label}: 'expect' moet 'reachable' of 'unreachable' zijn (gevonden: '$($t.expect)')."
        }
    }
}