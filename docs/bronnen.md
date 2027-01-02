# NetDeploy – Bronnen
 
### Algemeen

| Bron | Gebruikt voor |
|---|---|
| [PowerShell-documentatie](https://learn.microsoft.com/en-us/powershell/scripting/overview) | algemene kennis over PowerShell en modules |
| [Docker-documentatie](https://docs.docker.com/get-started/docker-overview/) | hoe containers, images en netwerken werken |
| [JSON](https://www.json.org/json-en.html) | opbouw van het configuratiebestand (objecten, lijsten, waarden) |

### Docker
 
| Bron | Gebruikt voor |
|---|---|
| [`docker network create`](https://docs.docker.com/reference/cli/docker/network/create/) | bridge-netwerken met `--subnet`, `--gateway` en `--label` (`Private/Deployer.ps1`) |
| [`docker network connect`](https://docs.docker.com/reference/cli/docker/network/connect/) | routers met een vast IP (`--ip`) aan extra netwerken koppelen (`Private/Deployer.ps1`) |
| [`docker container run`](https://docs.docker.com/reference/cli/docker/container/run/) | `--cap-add NET_ADMIN` en `--sysctl net.ipv4.ip_forward=1` bij het aanmaken van containers (`Private/Deployer.ps1`, `Private/Preflight.ps1`) |
| [`docker container exec`](https://docs.docker.com/reference/cli/docker/container/exec/) | routes zetten en pingen binnen een container (`Private/Docker.ps1`, `Private/Routing.ps1`, `Private/Tester.ps1`) |
| [nicolaka/netshoot](https://github.com/nicolaka/netshoot) | standaardimage met `ip`, `ping` en andere netwerktools |
 
### Netwerken
 
| Bron | Gebruikt voor |
|---|---|
| [RFC 4632: Classless Inter-domain Routing (CIDR)](https://www.rfc-editor.org/rfc/rfc4632) | CIDR-notatie (adres/prefixlengte), de basis voor de subnetberekeningen in `Private/IpTools.ps1` |
| [RFC 1918: Address Allocation for Private Internets](https://www.rfc-editor.org/rfc/rfc1918) | keuze voor private adressen (`10.0.0.0/8`) in de voorbeeldtopologieën |
| [ip-route(8), Linux manual page](https://man7.org/linux/man-pages/man8/ip-route.8.html) | `ip route replace`, `ip route del default` en de default route (`Private/Routing.ps1`) |
 
### PowerShell
 
| Bron | Gebruikt voor |
|---|---|
| [about_Functions_CmdletBindingAttribute](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_functions_cmdletbindingattribute) | `[CmdletBinding()]`, parameter sets en `SupportsShouldProcess` in de publieke commando's |
| [Everything you wanted to know about ShouldProcess](https://learn.microsoft.com/powershell/scripting/learn/deep-dives/everything-about-shouldprocess) | `-WhatIf` en `-Confirm` in `Remove-NetDeployLab` |
| [about_Try_Catch_Finally](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_try_catch_finally) | foutafhandeling, rollback en het rapport in `finally` (`Public/Invoke-NetDeploy.ps1`) |
| [about_Splatting](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_splatting) | argumenten doorgeven aan `docker` (`& docker @Arguments`) en aan commando's in de tests |
| [about_Comment_Based_Help](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_comment_based_help) | de help bij de vier publieke commando's (`Get-Help`) |
| [ConvertFrom-Json](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/convertfrom-json) | het JSON-bestand inlezen (`Public/Import-NetDeployConfig.ps1`) |
| [How to write a PowerShell module manifest](https://learn.microsoft.com/powershell/scripting/developer/module/how-to-write-a-powershell-module-manifest) | `NetDeploy.psd1`: versie, minimale PowerShell-versie en `FunctionsToExport` |
 
### Pester
 
| Bron | Gebruikt voor |
|---|---|
| [Pester: Quick Start](https://pester.dev/docs/quick-start) | opbouw van de tests met `Describe`, `Context`, `It` en `Should` |
| [Pester: Mocking](https://pester.dev/docs/usage/mocking) | `Mock` en `Should -Invoke -Times -Exactly`: Docker en de fases vervangen in de unit tests |
| [Pester: Unit testing within modules](https://pester.dev/docs/usage/modules) | `Mock -ModuleName` voor private functies van de module |
| [Pester: InModuleScope](https://pester.dev/docs/commands/InModuleScope) | private functies rechtstreeks testen, met `-Parameters` |
| [Pester: TestDrive](https://pester.dev/docs/usage/testdrive) | tijdelijke map voor logs, rapporten en JSON-bestanden in de tests |
| [Pester: Tags](https://pester.dev/docs/usage/tags) | de integratietest een tag geven (`-Tag 'Integration'`) en overslaan bij het draaien van de tests |
 
### Eigen onderzoek en vergelijking
 
- [`docs/research.md`](research.md): eigen experimenten met `NET_ADMIN` en IP-forwarding in containers
- [`docs/vergelijking.md`](vergelijking.md): de bronnen over Docker Compose en Containerlab staan onderaan dat document