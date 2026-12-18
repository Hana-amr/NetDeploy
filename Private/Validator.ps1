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