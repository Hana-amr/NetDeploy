# NetDeploy
 
NetDeploy is een PowerShell-module die een netwerktopologie beschrijft in een JSON-bestand,
die topologie **valideert**, **uitrolt in Docker**, **routing configureert**, **connectiviteit test**
en de resultaten in een **HTML-rapport** zet.
 
```powershell
Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json
```
 
## Probleemstelling
 
Bij het bouwen van netwerklabs moeten studenten en netwerkbeheerders vaak dezelfde stappen herhalen:
netwerken aanmaken, systemen verbinden, routing configureren en controleren of alles werkt.
 
Tools zoals Docker Compose en Containerlab kunnen containers uitrollen, maar controleren niet
automatisch of een topologie logisch correct is opgebouwd en werkt zoals verwacht.
Configuratiefouten worden daardoor pas tijdens het testen ontdekt.

Een uitgewerkte vergelijking met Docker Compose en Containerlab staat in [`docs/vergelijking.md`](docs/vergelijking.md).

## Oplossing
 
De gebruiker beschrijft de topologie (netwerken, routers, hosts en verwachte connectiviteit)
in een JSON-bestand en voert één PowerShell-commando uit. NetDeploy doorloopt dan automatisch:
 
1. Configuratiebestand inlezen
2. Configuratie valideren (stopt bij fouten)
3. Omgeving controleren (preflight: Docker, images, NET_ADMIN, bestaand lab)
4. Docker-netwerken aanmaken
5. Containers deployen (hosts en Linux-routers)
6. Routing configureren (IP-forwarding en statische routes)
7. Connectiviteit testen en vergelijken met de verwachtingen
8. HTML-rapport genereren
 
Loopt de deployment of de routing mis, dan ruimt NetDeploy automatisch op wat al aangemaakt was (rollback).
 
## Functionaliteiten
 
- JSON-configuratiebestand inlezen
- Validatie van netwerkconfiguraties (14 controles)
- Detectie van dubbele IP-adressen
- Detectie van overlappende subnetten
- Preflight-controle van de omgeving
- Deployment van Docker-netwerken
- Deployment van hosts en meerdere Linux-routercontainers
- Configuratie van IP-adressen
- Configuratie van statische routing tussen meerdere routercontainers
- Automatische connectiviteitstesten
- Logging
- HTML-rapportering
- Rollback bij fouten tijdens de deployment
- Pester-tests (unit tests en een integratietest)
- Opruimen van de uitgerolde omgeving
 
## Vereisten
 
| Onderdeel | Versie | Opmerking |
|---|---|---|
| PowerShell | 7.0 of hoger | staat zo in `NetDeploy.psd1` |
| Docker Desktop | getest met 29.9.2 | met Linux-containers |
| Git | | om de repo te clonen |
| Pester | 5 of hoger | enkel voor de tests; getest met 6.3.0 |
 
Ontwikkeld en getest op Windows met Visual Studio Code.
 
## Installatie
 
1. Clone de repo:
   ```powershell
   git clone https://github.com/Hana-amr/NetDeploy.git
   cd NetDeploy
   ```
2. Start Docker Desktop.
3. Importeer de module in PowerShell 7:
   ```powershell
   Import-Module ./NetDeploy.psd1
   Get-Command -Module NetDeploy
   ```
   Je ziet vier commando's: `Invoke-NetDeploy`, `Import-NetDeployConfig`, `Test-NetDeployConfig`
   en `Remove-NetDeployLab`.
4. Enkel voor de tests, als Pester nog niet geïnstalleerd is:
   ```powershell
   Install-Module Pester -Scope CurrentUser -Force
   ```
 
Alle containers gebruiken standaard het image `nicolaka/netshoot:latest`. De preflight downloadt het
automatisch als het nog niet aanwezig is.
 
## Snel starten
 
```powershell
Import-Module ./NetDeploy.psd1
 
# 1. Enkel valideren (geen Docker nodig)
Test-NetDeployConfig -Path ./examples/basic-two-routers.json
 
# 2. Alles uitvoeren: valideren, deployen, routing, testen, rapport
$r = Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json
 
# 3. Het rapport openen in de browser
Invoke-Item $r.ReportPath
 
# 4. Het lab opruimen
Remove-NetDeployLab -Name basic-lab
```
 
Eindigt stap 2 met `[OK]   NetDeploy GESLAAGD`, dan werkt alles.
 
## Gebruik
 
### `Invoke-NetDeploy`
 
Het hoofdcommando: voert alle fases na elkaar uit.
 
```powershell
Invoke-NetDeploy -ConfigPath <pad naar JSON> [opties]
```
 
| Parameter | Betekenis |
|---|---|
| `-ConfigPath` | het JSON-bestand met de topologie (verplicht) |
| `-ValidateOnly` | enkel inlezen en valideren, niets deployen |
| `-SkipTests` | geen connectiviteitstesten uitvoeren |
| `-Cleanup` | het lab na afloop meteen opruimen |
| `-Force` | een bestaand lab met dezelfde naam eerst opruimen |
| `-NoRollback` | bij een fout tijdens deployment of routing het lab laten staan (om het te onderzoeken) |
| `-NoPull` | ontbrekende images niet downloaden |
| `-ReportPath` | eigen pad voor het rapport (standaard `reports/netdeploy-<lab>-<datum>-<tijd>.html`) |
| `-LogDirectory` | eigen map voor het logbestand (standaard `logs`) |
 
Voorbeelden:
```powershell
# Volledige run; het lab blijft daarna draaien
Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json
 
# Bestaand lab vervangen en achteraf opruimen
Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json -Force -Cleanup
 
# Configuratie met fouten: stopt bij de validatie, er wordt niets gedeployed
Invoke-NetDeploy -ConfigPath ./examples/invalid-config.json
```
 
Het commando geeft een object terug:
 
| Eigenschap | Inhoud |
|---|---|
| `Success` | `True` als alles lukte en alle testen klopten |
| `Lab` | de naam van het lab |
| `Stage` | waar de run eindigde: `Inlezen`, `Validatie`, `Preflight`, `Deployment`, `Configuratie`, `Testen` of `Klaar` |
| `ErrorMessage` | de fout, met de fase ervoor, bv. `[Preflight] ...` |
| `ReportPath` | pad naar het HTML-rapport |
| `LogPath` | pad naar het logbestand |
| `Tests` | de resultaten van de connectiviteitstesten |
 
### Andere commando's
 
| Commando | Wat het doet |
|---|---|
| `Test-NetDeployConfig -Path <json>` | voert de 14 validatiecontroles uit en geeft per controle `Check`, `Passed` en `Message` |
| `Test-NetDeployConfig -Path <json> -Quiet` | geeft enkel `True` (geldig) of `False` |
| `Import-NetDeployConfig -Path <json>` | leest het JSON-bestand in en vult standaardwaarden aan |
| `Remove-NetDeployLab -Name <lab>` | verwijdert alle containers en netwerken van een lab |
| `Remove-NetDeployLab -ConfigPath <json>` | idem, de labnaam komt uit het JSON-bestand |
| `Remove-NetDeployLab -Name <lab> -WhatIf` | toont wat verwijderd zou worden, zonder iets te verwijderen |
 
Enkel de fouten tonen:
```powershell
Test-NetDeployConfig -Path ./examples/invalid-config.json | Where-Object { -not $_.Passed }
```
 
De vier commando's hebben ingebouwde help, bv. `Get-Help Invoke-NetDeploy -Full`.
 
## Het JSON-bestand
 
Een topologie bestaat uit vijf onderdelen: een labnaam, netwerken, routers, hosts en testen. Een minimaal voorbeeld:
 
```json
{
  "name": "mini-lab",
  "networks": [ { "name": "lan1", "subnet": "10.10.1.0/24" } ],
  "routers":  [ { "name": "R1", "interfaces": [ { "network": "lan1", "ip": "10.10.1.254" } ] } ],
  "hosts":    [ { "name": "PC1", "network": "lan1", "ip": "10.10.1.10", "gateway": "10.10.1.254" } ],
  "tests":    [ { "source": "PC1", "target": "R1", "expect": "reachable" } ]
}
```
 
Volledig voorbeeld: [`examples/basic-two-routers.json`](examples/basic-two-routers.json).
Alle velden en de 14 validatiecontroles: [`docs/json-formaat.md`](docs/json-formaat.md).
 
 
## Resultaten
 
| Wat | Waar | Inhoud |
|---|---|---|
| Console | het PowerShell-venster | een regel per stap: `[OK]`, `[INFO]`, `[WARN]` of `[FOUT]`, in kleur |
| Logbestand | `logs/netdeploy-<datum>-<tijd>.log` | dezelfde berichten, met datum en tijd |
| Rapport | `reports/netdeploy-<lab>-<datum>-<tijd>.html` | vier samenvattingskaarten, topologie, validatie en preflight, deployment (netwerken, containers, routing), connectiviteit en de verschillen tussen verwacht en werkelijk |
| Docker | Docker Desktop of `docker ps` | containers en netwerken `nd-<lab>-...` met het label `netdeploy.lab=<lab>` |
 
Er komt altijd een rapport, ook als de run mislukt. Open het in een browser (`Invoke-Item <pad>`).
`logs/` en `reports/` staan in `.gitignore`.
 
## Tests
 
```powershell
Invoke-Pester ./tests -Output Detailed              # alle 84 tests
Invoke-Pester ./tests -ExcludeTag Integration       # de 83 unit tests, zonder echte containers
Invoke-Pester ./tests/Integration.Tests.ps1         # enkel de integratietest
```
 
| Bestand | Tests | Wat |
|---|---|---|
| `IpTools.Tests.ps1` | 17 | IP- en subnetberekeningen |
| `ConfigParser.Tests.ps1` | 9 | inlezen van het JSON-bestand |
| `Validator.Tests.ps1` | 21 | de validatiecontroles |
| `Deployment.Tests.ps1` | 10 | netwerken, containers, routing en opruimen, met een mock van Docker |
| `Tester.Tests.ps1` | 8 | connectiviteitstesten, met een mock van Docker |
| `Report.Tests.ps1` | 7 | het HTML-rapport |
| `InvokeNetDeploy.Tests.ps1` | 11 | het hoofdcommando: volgorde, stoppen bij fouten, rollback, opties |
| `Integration.Tests.ps1` | 1 | de voorbeeldtopologie echt deployen, testen en opruimen in Docker |
 
De unit tests vervangen Docker door een mock: ze controleren welke docker-commando's NetDeploy
uitvoert, zonder echte containers. De integratietest gebruikt echte containers
(± 20 seconden) en wordt overgeslagen als Docker niet draait.
 
## Problemen oplossen
 
Veelvoorkomende meldingen en hoe je zelf in een lab kijkt: [`docs/problemen-oplossen.md`](docs/problemen-oplossen.md).
 
 
## Ontwerpkeuzes
 
- **Linux-containers als routers:** `--sysctl net.ipv4.ip_forward=1` bij het aanmaken en statische routes
  met `ip route`. Achteraf aanzetten kan niet, omdat `/proc/sys` in een container read-only is
  (zie [`docs/research.md`](docs/research.md)).
- **`NET_ADMIN` voor alle containers:** zonder deze capability mag een container geen routes instellen.
- **Default route van Docker vervangen:** hosts krijgen hun router als gateway, routers verliezen hun
  default route via Docker. Zo loopt verkeer echt via de routers en zijn "unreachable"-testen betrouwbaar.
- **Alle docker-commando's via één functie (`Invoke-Docker`):** zo kan Pester Docker vervangen door een mock.
- **Labels (`netdeploy.lab=<lab>`):** opruimen verwijdert enkel wat NetDeploy zelf aanmaakte.
 
## Projectstructuur
 
```
NetDeploy/
├── Public/                        commando's voor de gebruiker
│   ├── Invoke-NetDeploy.ps1         alle fases in één commando
│   ├── Import-NetDeployConfig.ps1   JSON inlezen
│   ├── Test-NetDeployConfig.ps1     validatie
│   └── Remove-NetDeployLab.ps1      opruimen
├── Private/                       interne functies
│   ├── IpTools.ps1                  IP- en subnetberekeningen
│   ├── Logger.ps1                   logging naar console en bestand
│   ├── Validator.ps1                validatiecontroles
│   ├── Docker.ps1                   docker-commando's uitvoeren
│   ├── Preflight.ps1                omgeving controleren
│   ├── Deployer.ps1                 netwerken en containers aanmaken
│   ├── Routing.ps1                  IP-forwarding en statische routes
│   ├── Tester.ps1                   connectiviteitstesten
│   └── Report.ps1                   HTML-rapport
├── tests/                         Pester-tests
├── examples/                      voorbeeldtopologieën (JSON)
├── docs/
│   ├── checklist.md                 voortgang
│   ├── development_log.md           ontwikkellogboek
│   ├── research.md                  onderzoek en experimenten
│   ├── json-formaat.md              alle velden en validatiecontroles
│   └── problemen-oplossen.md        foutmeldingen en oplossingen
│   ├── vergelijking.md              vergelijking met Docker Compose en Containerlab
├── .gitignore
├── NetDeploy.psd1                 module-manifest
├── NetDeploy.psm1                 laadt alle functies
└── README.md
```
 
## Mogelijke uitbreidingen
 
- Ondersteuning voor dynamische routingprotocollen
- Geautomatiseerde controle van routingtabellen
- Genereren van netwerkdiagrammen
- DNS-services binnen de topologie
- GitHub Actions voor automatische testing
- Uitgebreidere rapportering met statistieken
- Complexere voorbeeldtopologieën

## Bronnen

- [PowerShell-documentatie (Microsoft Learn)](https://learn.microsoft.com/en-us/powershell/scripting/overview)
- [Docker-documentatie](https://docs.docker.com/get-started/docker-overview/)
- [Pester-documentatie](https://pester.dev/docs/quick-start)
- [JSON](https://www.json.org/json-en.html)
- [netshoot (troubleshooting-container)](https://github.com/nicolaka/netshoot)
