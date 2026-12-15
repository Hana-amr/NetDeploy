function Invoke-NetDeploy {
    <#
    .SYNOPSIS
        Valideert, deployt, test en rapporteert een netwerktopologie.
    .PARAMETER ConfigPath
        Pad naar het JSON-configuratiebestand.
    .EXAMPLE
        Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $ConfigPath
    )

    Write-Host "NetDeploy gestart met configuratie '$ConfigPath'"
    Write-Host 'Nog niet geïmplementeerd: volgt in fase 2.'
}