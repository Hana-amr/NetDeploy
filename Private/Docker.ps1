# Alle communicatie met Docker loopt via deze functies.
# Daardoor kan Pester ze later vervangen door een mock (tests zonder echte Docker).

function Invoke-Docker {
    # Voert een docker-commando uit en geeft ExitCode, Success en Output terug.
    param(
        [Parameter(Mandatory)]
        [string[]] $Arguments
    )

    $ErrorActionPreference = 'Continue'
    Write-Verbose "docker $($Arguments -join ' ')"

    $output   = & docker @Arguments 2>&1
    $exitCode = $LASTEXITCODE
    $text     = (@($output) | ForEach-Object { "$_" }) -join "`n"

    [pscustomobject]@{
        ExitCode = $exitCode
        Success  = ($exitCode -eq 0)
        Output   = $text.Trim()
    }
}

function Invoke-DockerChecked {
    # Zoals Invoke-Docker, maar gooit een fout als het commando mislukt.
    param(
        [Parameter(Mandatory)]
        [string[]] $Arguments
    )

    $result = Invoke-Docker -Arguments $Arguments
    if (-not $result.Success) {
        throw "Docker-commando mislukt (exit $($result.ExitCode)): docker $($Arguments -join ' ')`n$($result.Output)"
    }
    return $result
}

function Invoke-ContainerCommand {
    # Voert een commando uit BINNEN een container (docker exec).
    param(
        [Parameter(Mandatory)] [string]   $Container,
        [Parameter(Mandatory)] [string[]] $Command
    )

    return Invoke-Docker -Arguments (@('exec', $Container) + $Command)
}

function Get-ResourceName {
    # Docker-naam voor een netwerk of container: nd-<lab>-<naam>, in kleine letters.
    param(
        [Parameter(Mandatory)] [string] $Lab,
        [Parameter(Mandatory)] [string] $Name
    )

    return ('nd-{0}-{1}' -f $Lab, $Name).ToLowerInvariant()
}