# Hulpfuncties voor IPv4-berekeningen.
# Een IP-adres wordt omgezet naar een getal, zodat we kunnen rekenen en vergelijken.

function Test-IPv4Address {
    # Geeft $true als de tekst een geldig IPv4-adres is (4 getallen van 0 tot 255).
    param([string] $IpAddress)

    if ($IpAddress -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    foreach ($octet in $IpAddress.Split('.')) {
        if ([int]$octet -gt 255) { return $false }
    }
    return $true
}

function ConvertTo-IPv4Int {
    # 192.168.1.10 -> 3232235786
    param([string] $IpAddress)

    if (-not (Test-IPv4Address $IpAddress)) {
        throw "Ongeldig IPv4-adres: '$IpAddress'"
    }
    $o = $IpAddress.Split('.') | ForEach-Object { [long]$_ }
    return ($o[0] * 16777216) + ($o[1] * 65536) + ($o[2] * 256) + $o[3]
}

function ConvertFrom-IPv4Int {
    # 3232235786 -> 192.168.1.10
    param([long] $Value)

    $a = [math]::Floor($Value / 16777216) % 256
    $b = [math]::Floor($Value / 65536) % 256
    $c = [math]::Floor($Value / 256) % 256
    $d = $Value % 256
    return "$a.$b.$c.$d"
}

function ConvertFrom-Cidr {
    # Ontleedt een subnet zoals 10.10.1.0/24 naar netwerkadres, broadcastadres en grootte.
    param([string] $Cidr)

    if ($Cidr -notmatch '^(?<ip>\d{1,3}(\.\d{1,3}){3})/(?<prefix>\d{1,2})$') {
        throw "Ongeldige CIDR-notatie: '$Cidr' (verwacht bv. 10.10.1.0/24)"
    }
    $prefix = [int]$Matches.prefix
    if ($prefix -lt 1 -or $prefix -gt 30) {
        throw "Ongeldige prefix in '$Cidr' (toegelaten: /1 tot /30)"
    }

    $ip      = ConvertTo-IPv4Int $Matches.ip
    $size    = [long][math]::Pow(2, 32 - $prefix)
    $network = $ip - ($ip % $size)

    if ($network -ne $ip) {
        $correct = "$(ConvertFrom-IPv4Int $network)/$prefix"
        throw "'$Cidr' is geen netwerkadres. Bedoel je ${correct}?"
    }

    return [pscustomobject]@{
        Cidr      = $Cidr
        Prefix    = $prefix
        Size      = $size
        Network   = $network
        Broadcast = $network + $size - 1
    }
}

function Test-IpInSubnet {
    # Ligt het IP-adres binnen het subnet?
    param([string] $IpAddress, [string] $Cidr)

    $subnet = ConvertFrom-Cidr $Cidr
    $ip = ConvertTo-IPv4Int $IpAddress
    return ($ip -ge $subnet.Network -and $ip -le $subnet.Broadcast)
}

function Test-SubnetOverlap {
    # Overlappen twee subnetten?
    param([string] $CidrA, [string] $CidrB)

    $a = ConvertFrom-Cidr $CidrA
    $b = ConvertFrom-Cidr $CidrB
    return ($a.Network -le $b.Broadcast -and $b.Network -le $a.Broadcast)
}

function Get-DockerGateway {
    # Docker gebruikt het eerste bruikbare adres (.1) als gateway naar de host.
    param([string] $Cidr)

    $subnet = ConvertFrom-Cidr $Cidr
    return ConvertFrom-IPv4Int ($subnet.Network + 1)
}