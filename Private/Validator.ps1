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