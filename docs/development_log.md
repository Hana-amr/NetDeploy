# NetDeploy – Ontwikkellogboek

Per werksessie: wat ik gedaan heb, waarom, welke problemen ik tegenkwam en wat ik geleerd heb.
Dit logboek gebruik ik ook om mijn verdediging voor te bereiden.

---

## 2026-12-01 – Start project

**Gedaan**
- GitHub-repo aangemaakt en gecloned
- Mappenstructuur, README, checklist en development_log toegevoegd

**Waarom**
- Duidelijke structuur vanaf het begin: publieke commando's (`Public/`), interne onderdelen (`Private/`),
  tests (`tests/`), voorbeelden (`examples/`) en documentatie (`docs/`) zitten apart.
- Gegenereerde output (`logs/`, `reports/`) staat in `.gitignore` en hoort niet in Git.
- Met de checklist kan ik mijn voortgang opvolgen per coachingmoment.
- In lege mappen staat een `.gitkeep`-bestand, omdat Git geen lege mappen bewaart. Zodra er echte bestanden in een map staan, mag het weg.

**Volgende stap**
- JSON-formaat vastleggen en NET_ADMIN-experiment doen

---

## 2026-12-03

## JSON-formaat en voorbeeldtopologie

**Gedaan**
- JSON-formaat vastgelegd met vijf onderdelen: `name`, `networks`, `routers`, `hosts` en `tests`
- Voorbeeldtopologie `examples/basic-two-routers.json` gemaakt: twee routers (R1, R2),
  vier netwerken (lan1, lan2, lan3, transit), drie hosts (PC1, PC2, Server1) en drie testen

**Waarom**
- Routers krijgen `.254` en niet `.1`: Docker gebruikt het `.1`-adres van elk subnet zelf
  als gateway naar de host. Dat adres gebruiken zou een conflict geven.
- Een transitnetwerk verbindt R1 en R2, zodat verkeer echt over meerdere routers moet.
- Routes staan in beide richtingen: anders komt een ping wel aan, maar het antwoord niet terug.
- R1 heeft bewust geen route naar lan3. Daardoor kan PC1 Server1 niet bereiken,
  wat ik test met `"expect": "unreachable"`.

**Getest**
- Controle of de JSON geldig is:
  `Get-Content examples/basic-two-routers.json -Raw | ConvertFrom-Json`
  → alle onderdelen worden correct ingelezen.
- Geneste onderdelen bekeken met `$c.routers[0].interfaces` en `$c.routers[0].routes`.

**Geleerd**
- PowerShell toont geneste lijsten als `System.Object[]`. Dat is geen fout,
  je kan ze bekijken door de eigenschap apart op te vragen.

**Volgende stap**
- NET_ADMIN-experiment: testen of een container routes mag aanpassen

## NIET_ADMIN-experiment

**Gedaan**
- Getest of containers routes mogen aanpassen en hoe IP-forwarding werkt (zie `docs/research.md`)

**Geleerd**
- Zonder `NET_ADMIN` geen routes aanpassen → alle containers krijgen deze capability
- IP-forwarding kan enkel bij het starten aangezet worden (`--sysctl`), niet achteraf
- Mijn verwachting dat forwarding standaard uit stond, klopte niet bij Docker Desktop.
  Ik zet het toch altijd expliciet aan, zodat het op elke omgeving werkt.

**Volgende stap**
- Module-skelet: `NetDeploy.psd1` en `NetDeploy.psm1`

---
## 2026-12-04 – Module-skelet

**Gedaan**
- Manifest `NetDeploy.psd1` gegenereerd met `New-ModuleManifest`
- `NetDeploy.psm1` laadt alle scripts uit `Private/` en `Public/` en exporteert enkel de functies uit `Public/`
- Eerste versie van `Invoke-NetDeploy` met verplichte parameter `-ConfigPath` en ingebouwde help

**Waarom**
- Scheiding Public/Private: de gebruiker kent maar één commando, de interne onderdelen
  kunnen veranderen zonder dat de gebruiker er iets van merkt.
- `PowerShellVersion = 7.0`: de module werkt enkel in PowerShell 7.
- `[CmdletBinding()]` geeft de functie automatisch parameters zoals `-Verbose` en `-ErrorAction`.

**Getest**
- `Import-Module ./NetDeploy.psd1 -Force` → laadt zonder fouten
- `Get-Command -Module NetDeploy` → enkel `Invoke-NetDeploy` (versie 0.1.0)
- `Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json` → werkt
- `Get-Help Invoke-NetDeploy -Examples` → toont de help

**Geleerd**
- Na een aanpassing moet de module herladen worden met `Import-Module -Force`.

**Volgende stap**
- Fase 2: configuratieparser

## 2026-12-15 – Configuratieparser

**Gedaan**
- `Import-NetDeployConfig` (publiek commando) leest het JSON-bestand in
- Controles: bestand bestaat, niet leeg, geldige JSON, JSON-object
- Standaardwaarden: ontbrekende lijsten worden lege lijsten, standaardimage netshoot per node

**Waarom**
- De parser controleert enkel de vorm, de validator later de inhoud (één verantwoordelijkheid per onderdeel)
- Eigen foutmeldingen met de bestandsnaam zijn duidelijker dan de technische fout van PowerShell
- Publiek commando met prefix `NetDeploy`: bruikbaar zonder deployment, geen botsing met andere modules

**Getest**
- Geldig bestand → ingelezen, alle hosts kregen het standaardimage
- Onbestaand bestand, kapotte JSON, leeg bestand en JSON-lijst → telkens een duidelijke fout

**Volgende stap**
- IP-hulpfuncties (IP ↔ getal, CIDR, binnen subnet, overlap)

## 2026-12-16 – IP-hulpfuncties

**Gedaan**
- `Private/IpTools.ps1`: geldig IP controleren, IP ↔ getal, CIDR ontleden,
  IP binnen subnet, overlap van subnetten, Docker-gateway bepalen

**Waarom**
- Een IP-adres omzetten naar een getal maakt rekenen en vergelijken eenvoudig:
  - grootte = 2^(32 − prefix)
  - netwerkadres = IP − (IP mod grootte)
  - broadcast = netwerkadres + grootte − 1
- Private functies: alleen de validator heeft ze nodig, niet de gebruiker
- `[long]` in plaats van `[int]`: IP-adressen gaan tot ~4,3 miljard, een int maar tot ~2,1 miljard
- Een subnet dat geen netwerkadres is (bv. 10.10.1.5/24) wordt geweigerd, met de juiste waarde als suggestie

**Getest**
- Via `& (Get-Module NetDeploy) { ... }`, om private functies binnen de module uit te voeren
- Alle controles gaven het verwachte resultaat

**Geleerd**
- In PowerShell 7 mag `?` in een variabelenaam staan: `"$correct?"` werkt niet,
  `"${correct}?"` wel

**Volgende stap**
- Logger (logbestand + console)

## 2026-12-16 – Logger

**Gedaan**
- `Private/Logger.ps1`: `Initialize-Log` maakt per run een logbestand met datum en tijd,
  `Write-Log` schrijft naar de console (met kleur) en naar het logbestand

**Waarom**
- Console: de gebruiker ziet live wat er gebeurt. Logbestand: achteraf nalezen wat er misliep.
- `$script:LogFile` hoort bij de hele module, zodat `Write-Log` het bestand van `Initialize-Log` kent
- Eén bestand per run: oude logs worden nooit overschreven
- `[ValidateSet]` laat enkel de niveaus Info, Success, Warning en Error toe

**Getest**
- Vier berichten met elk niveau → juiste kleuren in de console, alle regels in het logbestand
- `git status` toont `logs/` niet → `.gitignore` werkt

**Volgende stap**
- Validator (`Test-NetDeployConfig`)

## 2026-12-16

## Validator deel A: netwerkcontroles

**Gedaan**
- `Public/Test-NetDeployConfig.ps1`: publiek commando, geeft per controle Passed/Message terug, met `-Quiet` enkel True/False
- `Private/Validator.ps1`: `Test-NetworkDefinitions` controleert of er netwerken zijn, unieke namen, geldige subnetten en overlap

**Waarom**
- De validator zoekt alle fouten in één keer, zodat de gebruiker alles tegelijk kan verbeteren
- Een vaste lijst met controles maakt het mogelijk om ook geslaagde controles te tonen (nodig voor het rapport)
- Parameter sets: `-Path` voor de gebruiker, `-Config` voor `Invoke-NetDeploy` (bestand maar één keer lezen)
- Elk paar netwerken wordt maar één keer vergeleken (`$j = $i + 1`)

**Getest**
- Voorbeeldtopologie → alle controles geslaagd, `-Quiet` geeft True
- Bestand met dubbele naam, fout subnet en overlap → drie fouten gevonden, `-Quiet` geeft False

## Validator deel B: hosts en dubbele IP's

**Gedaan**
- `Get-NetworkMap`: opzoektabel netwerknaam → netwerk (met geldig subnet ja/nee)
- `Get-AddressIssue`: controleert of een IP bruikbaar is in een netwerk
- `Test-HostDefinitions`: host verwijst naar bestaand netwerk, IP binnen subnet
- `Test-DuplicateIps`: dubbele IP's over hosts en routerinterfaces heen

**Waarom**
- Netwerk-, broadcast- en Docker-gatewayadres liggen binnen het subnet, maar zijn niet bruikbaar
- Een host die naar een netwerk met een fout subnet verwijst, geeft geen extra melding:
  die fout werd al gemeld (geen dubbele meldingen)
- `Get-AddressIssue` wordt ook gebruikt voor routerinterfaces: de logica staat op één plaats
- Dubbele IP's bij enkel routers vallen onder een aparte controle, zoals in mijn voorstel

**Getest**
- Voorbeeldtopologie → nog steeds alles geslaagd
- Testbestand met zes bewuste fouten → alle zes gevonden

## Validator deel C: routers en gateways

**Gedaan**
- `Test-NodeNames`: routers en hosts hebben een unieke naam
- `Test-RouterDefinitions`: interfaces (aanwezig, bestaand netwerk, binnen subnet, max. één per netwerk)
  en statische routes (geldige bestemming, next hop bestaat en is rechtstreeks bereikbaar)
- `Test-HostGateways`: gateway van een host is een routerinterface in het subnet van de host

**Waarom**
- Een next hop moet rechtstreeks bereikbaar zijn: een router kan alleen doorsturen naar
  iemand in een netwerk waarop hij zelf aangesloten is
- Een foute gateway zou pas bij het testen opvallen; nu wordt het vooraf gevonden
- Unieke namen: ze worden later Docker-containernamen. Hashtables zijn niet hoofdlettergevoelig,
  dus R1 en r1 tellen als dubbel
- `Where-Object { $_ }` filtert lege elementen weg als `interfaces` of `routes` ontbreekt

**Getest**
- Voorbeeldtopologie → alles geslaagd
- Testbestand met 10 bewuste routerfouten → alle 10 gevonden

**Geleerd**
- `"${label}:"`: zonder accolades leest PowerShell `$label:` als een variabele uit een "schijf" (zoals `$env:`)
- Member enumeration: `$Config.routers.interfaces.ip` haalt alle IP's van alle routers in één keer op

## Voorbeeld met bewuste fouten

**Gedaan**
- `examples/invalid-config.json`: één bewuste fout per controle uit mijn voorstel (9 fouten)

**Waarom**
- Demobestand: met één commando toon ik dat de validator alle fouten uit mijn voorstel vindt
- Eén fout per controle, zodat ik ze tijdens de demo één voor één kan aanwijzen

**Getest**
- `Test-NetDeployConfig -Path ./examples/invalid-config.json` → precies 9 fouten,
  de 4 aanvullende controles geslaagd

## 2026-12-18 – Pester-tests

**Gedaan**
- `tests/IpTools.Tests.ps1` (17 tests), `tests/ConfigParser.Tests.ps1` (9 tests),
  `tests/Validator.Tests.ps1` (19 tests): samen 45 tests, allemaal geslaagd

**Waarom**
- Automatische tests vervangen het handmatig opnieuw typen: na elke aanpassing toont
  `Invoke-Pester` meteen of ik iets kapotgemaakt heb
- Per functie positieve en negatieve tests (wat moet lukken en wat geweigerd moet worden)
- Private functies testen met `InModuleScope`
- `$TestDrive`: tijdelijke map die Pester zelf opruimt, voor testbestanden
- Validator: per test een verse geldige topologie met één bewuste fout,
  zodat tests onafhankelijk zijn en een rode test meteen de kapotte controle aanwijst
- Een test op `invalid-config.json` beschermt mijn demobestand

**Geleerd**
- Pester 6.3.0 werd geïnstalleerd (nieuwste versie) en werkt met dezelfde schrijfwijze als Pester 5
- Een foutmelding testen: `{ ... } | Should -Throw '*tekst*'`, met een scriptblok
- `ConvertTo-Json` gaat standaard maar 2 niveaus diep: `-Depth 10` nodig voor de routers

## 2026-12-19 – Docker-wrapper

**Gedaan**
- `Private/Docker.ps1`: `Invoke-Docker`, `Invoke-DockerChecked`, `Invoke-ContainerCommand`, `Get-ResourceName`

**Waarom**
- Alle docker-commando's via één functie: in Pester vervang ik die later door een mock,
  zodat ik de deployer kan testen zonder echte containers
- `Invoke-Docker` geeft altijd een resultaat (ook bij een fout), `Invoke-DockerChecked`
  stopt bij een fout: zo kies ik per stap of een fout "normaal" mag zijn
- Namen krijgen de prefix `nd-<lab>-` in kleine letters, zodat mijn lab niet botst met andere containers

**Getest**
- Docker-versie opvragen, onbestaand image, resourcenaam, commando in een container,
  checked-versie bij een fout: alles zoals verwacht
- Mijn Docker-versie is 29.9.2

**Geleerd**
- Splatting (`@Arguments`): elk element van een lijst wordt een apart argument
- `2>&1` vangt ook de foutmeldingen van Docker op (stderr)
- `$LASTEXITCODE`: 0 = gelukt, iets anders = mislukt
- `docker image inspect` schrijft `[]` vóór zijn foutmelding

## 2026-12-19 – Preflight

**Gedaan**
- `Private/Preflight.ps1`: `Test-Prerequisite` controleert Docker CLI, Docker daemon,
  images (met automatisch downloaden), NET_ADMIN en of het lab al bestaat

**Waarom**
- De validator controleert de JSON, de preflight de omgeving (pc en Docker)
- Zonder preflight zou het deployen halverwege mislukken, met een half opgebouwd lab
- De NET_ADMIN-test is mijn experiment van 03/12, nu automatisch
- Zonder Docker of zonder image heeft verder controleren geen zin: daar stopt de preflight meteen
- Labels (`netdeploy.lab=<naam>`) maken het mogelijk om alles van een lab terug te vinden

**Getest**
- Voorbeeldtopologie → alle vijf de controles geslaagd
- Onbestaand image met `-NoPull` → fout bij de images, daarna stopt de preflight

## 2026-12-19 – Docker-netwerken aanmaken

**Gedaan**
- `Private/Deployer.ps1`: `New-DeploymentState` (houdt bij wat er aangemaakt werd)
  en `New-LabNetwork` (per netwerk een Docker bridge-netwerk)

**Waarom**
- Een Docker bridge-netwerk is een virtuele switch: containers erin kunnen elkaar rechtstreeks bereiken
- `--subnet` is nodig om later vaste IP-adressen te kunnen geven
- `--gateway` is het .1-adres dat Docker zelf gebruikt (berekend met `Get-DockerGateway`)
- `--label netdeploy.lab=<naam>`: zo vinden preflight en opruimen alles van het lab terug
- De state wordt meegegeven aan de functie: ook als er halverwege een fout is,
  blijft bewaard wat er al aangemaakt werd (nodig voor het rapport)
- Bij een fout: loggen, in de state zetten en stoppen (`throw`)

**Getest**
- Vier netwerken aangemaakt, gecontroleerd met `docker network ls` en `docker network inspect`
- Opnieuw aanmaken → fout "already exists" opgevangen, stopt na het eerste netwerk
- Met de hand opgeruimd met een filter op het label

**Geleerd**
- `List[object]` met `.Add()` groeit aan en blijft dezelfde lijst, ook in een andere functie
- `throw` zonder tekst in een `catch` gooit dezelfde fout opnieuw

## 2026-12-20 – Containers deployen

**Gedaan**
- `New-LabNode`: maakt een router- of hostcontainer aan, verbindt hem met zijn netwerken en start hem
- `Invoke-LabDeployment`: eerst netwerken, dan routers, dan hosts

**Waarom**
- Drie stappen (create → network connect → start): een router zit in meerdere netwerken
  en is bij het starten meteen volledig
- Vaste IP's via `--ip`: Docker geeft meteen het juiste adres, eenvoudiger dan achteraf met `ip addr add`
- `--cap-add NET_ADMIN` voor alle containers, `--sysctl net.ipv4.ip_forward=1` enkel voor routers
- `tail -f /dev/null` houdt de container wakker, zodat ik er met `docker exec` commando's in kan uitvoeren
- Labels `netdeploy.lab` en `netdeploy.role` om containers terug te vinden en te herkennen
- Een host wordt omgezet naar een lijst met één interface, zodat routers en hosts dezelfde code gebruiken

**Getest**
- Vier netwerken en vijf containers gestart, zichtbaar in Docker Desktop
- R2 heeft drie interfaces met de juiste IP's, IP-forwarding staat aan op de routers
- PC1 → R1 (zelfde netwerk) lukt, PC1 → PC2 (ander netwerk) lukt nog niet: er zijn nog geen routes

**Geleerd**
- Docker geeft elke container een default route naar de Docker-gateway (.1). Zolang die er staat,
  gaat verkeer naar andere netwerken naar de pc en niet naar onze routers.
- `$Host` is een automatische variabele in PowerShell: daarom gebruik ik `$h` voor een host

## 2026-12-21 – Statische routing

**Gedaan**
- `Private/Routing.ps1`: `Set-LabRouting` controleert IP-forwarding, verwijdert de default route
  van routers, zet statische routes en geeft hosts hun gateway (`Set-StaticRoute`)

**Waarom**
- Docker geeft elke container een default route naar de Docker-gateway (.1). Hosts moeten
  naar hun eigen router wijzen, anders gaat het verkeer naar de pc
- Routers verliezen hun default route: geen "achterdeur", dus betrouwbare "mag niet bereiken"-testen
- `ip route replace` in plaats van `add`: werkt ook als de route al bestaat (idempotent)
- Forwarding wordt gecontroleerd, niet aangezet: dat kan enkel bij het aanmaken (experiment 15/12)

**Getest**
- PC1 → PC2: gelukt, ttl 62 (twee routers)
- PC2 → Server1: gelukt, ttl 63 (één router)
- PC1 → Server1: "Destination Net Unreachable" van R1, zoals bedoeld

**Geleerd**
- De ttl daalt met 1 per router: zo zie je hoeveel routers een pakket passeerde

## 2026-12-22 – Opruimen

**Gedaan**
- `Public/Remove-NetDeployLab.ps1`: verwijdert alle containers en netwerken van een lab,
  op naam (`-Name`) of via het JSON-bestand (`-ConfigPath`)

**Waarom**
- Zoeken op label `netdeploy.lab=<naam>`: enkel wat NetDeploy zelf aanmaakte wordt verwijderd
- Eerst containers, dan netwerken: een netwerk met aangesloten containers kan niet weg
- `SupportsShouldProcess`: verwijderen is gevaarlijk, dus `-WhatIf` (tonen zonder te doen)
  en `-Confirm` (toestemming per stap) werken automatisch, zoals bij `Remove-Item`
- Een fout bij één resource is een waarschuwing, geen stop: zoveel mogelijk opruimen

**Getest**
- `-WhatIf` → 5 containers en 4 netwerken getoond, niets verwijderd
- Echt opruimen → alles verwijderd, `docker ps` en `docker network ls` leeg
- Opnieuw opruimen via `-ConfigPath` → "Geen resources gevonden", geen fout

**Geleerd**
- `Write-Host` verschijnt meteen, objecten worden verzameld voor een tabel en verschijnen later

## 2026-12-22 – Pester-tests met mock-Docker

**Gedaan**
- `tests/Deployment.Tests.ps1`: 10 tests voor netwerken, containers, routing en opruimen,
  zonder echte Docker. In totaal nu 55 tests, allemaal geslaagd.

**Waarom**
- Een mock vervangt `Invoke-Docker` tijdens de test: hij noteert welk docker-commando
  NetDeploy wilde uitvoeren en geeft een nep-resultaat terug
- Dankzij de Docker-wrapper moet ik maar één functie mocken om alles te testen
- Geen Docker nodig: de tests draaien overal en in een paar seconden
- Fouten nabootsen (forwarding uit, "Operation not permitted", netwerk bestaat al)
  is met een mock eenvoudig en met echte Docker moeilijk
- `BeforeEach`: elke test begint met een lege lijst en een "alles lukt"-Docker,
  een mock in een test overschrijft die alleen voor die test

**Getest**
- 10/10 geslaagd, ook met Docker Desktop uit
- Alle tests samen: 55/55

**Geleerd**
- `-WhatIf` toont zijn meldingen ook tijdens tests: dat is normaal

## 2026-12-23 – Connectiviteitstesten

**Gedaan**
- `Private/Tester.ps1`: `Resolve-TestTarget` (naam → IP) en `Invoke-ConnectivityTest`
  (ping vanuit de broncontainer, vergelijken met de verwachting)
- Validator: nieuwe controle "Connectiviteitstesten geldig" (bron en doel bestaan,
  targetIp is geldig, expect is reachable of unreachable)
- Pester: test aangepast van 13 naar 14 controles, 2 nieuwe tests

**Waarom**
- De kern van mijn voorstel: niet alleen "werkt het?", maar "werkt het zoals ontworpen?".
  Een verwachte "unreachable" is dus een geslaagde test.
- De testen in de JSON werden nog niet gevalideerd: een fout doel of een foute
  verwachting zou de tester verwarren

**Getest**
- Echte run: PC1 → PC2 en PC2 → Server1 reachable, PC1 → Server1 unreachable,
  alle drie zoals verwacht
- Pester: 57/57 geslaagd

**Geleerd**
- Docker Desktop stond nog uit: de fout "failed to connect to the docker API" toont waarom
  `Invoke-NetDeploy` straks eerst de preflight moet uitvoeren

  ## 2026-12-23 – HTML-rapport

**Gedaan**
- `Private/Report.ps1`: `New-HtmlReport` maakt een HTML-rapport met vier samenvattingskaarten,
  de topologie, validatie- en preflightresultaten, deploymentresultaten (netwerken, containers,
  routing) en connectiviteit, met een aparte sectie voor de verschillen tussen verwacht en werkelijk
- Hulpfuncties: `ConvertTo-HtmlText` (veilig maken), `ConvertTo-HtmlTable` (tabel bouwen),
  `Get-SectionStatus` (status van een kaart)

**Waarom**
- De secties komen rechtstreeks uit mijn voorstel: validatieresultaten, deploymentresultaten, connectiviteit
- HTML is tekst: een here-string `@" "@` vult de resultaten in met `$(...)`
- `HtmlEncode`: tekens zoals < en > worden veilig getoond in plaats van als code uitgevoerd
- Eén functie voor alle tabellen: mislukte rijen worden automatisch rood, met een badge per status
- CSS in het bestand zelf: het rapport werkt zonder internet of extra bestanden
- Rapporten komen in `reports/` (in `.gitignore`), de map wordt automatisch aangemaakt
- Ook zonder resultaten werkt het rapport: secties tonen dan "Niet uitgevoerd"

**Getest**
- Rapport waarin alles slaagt → GESLAAGD, geen verschillen
- Rapport met een bewust foute verwachting → MISLUKT, de test in het rood
  met de ping-uitvoer (Destination Net Unreachable)
- Rapport zonder resultaten → crasht niet, alles "Niet uitgevoerd"

## 2026-12-24 – Invoke-NetDeploy: alle fases in één commando

**Gedaan**
- `Public/Invoke-NetDeploy.ps1`: inlezen, validatie, preflight, deployment, routing,
  connectiviteitstesten en rapport, na elkaar en automatisch
- Parameters: -ValidateOnly, -SkipTests, -Cleanup, -Force, -NoRollback, -NoPull, -ReportPath, -LogDirectory

**Waarom**
- Mijn voorstel: de gebruiker voert één PowerShell-commando uit
- `try / catch / finally`: bij een fout stoppen de volgende fases, maar het rapport komt er altijd (finally)
- Bij validatie- of preflightfouten wordt er niets gedeployed
- Rollback: faalt de deployment halverwege, dan wordt het halve lab automatisch opgeruimd
- `$run.Stage` onthoudt de fase, zodat de foutmelding zegt waar het misliep
- Elke run krijgt een eigen rapport en logbestand met datum en tijd in de naam

**Getest**
1. Volledige run → GESLAAGD, rapport en log aangemaakt
2. Lab bestaat al → stopt bij de preflight
3. -Force -Cleanup → bestaand lab eerst weg, alles getest, achteraf opgeruimd
4. invalid-config.json → 9 fouten, niets gedeployed, rapport met de fouten
5. Rollback: een ander netwerk blokkeerde 10.10.3.0/24 → lan1 en lan2 aangemaakt,
   lan3 faalde ("Pool overlaps"), lan1 en lan2 automatisch weer verwijderd

**Geleerd**
- `finally` wordt altijd uitgevoerd, met of zonder fout
- Een try/catch binnen een try/catch: binnen de rollback doen, dan de fout opnieuw gooien

## 2026-12-30 – Tests voor fase 4 

**Gedaan**
- `tests/Tester.Tests.ps1` (8 tests): naam → IP, juiste ping-commando, vergelijking met de verwachting
- `tests/Report.Tests.ps1` (7 tests): bestand en map aanmaken, GESLAAGD/MISLUKT, rode rij en verschillen,
  "Niet uitgevoerd" zonder resultaten, HTML-tekens veilig, Belgische datum
- `tests/InvokeNetDeploy.Tests.ps1` (11 tests): volledige run, stoppen bij elke soort fout,
  rollback bij deployment- en routingfouten, -NoRollback, -ValidateOnly, -Force, -SkipTests
- In totaal nu 83 tests, allemaal geslaagd

**Waarom**
- Connectiviteitstesten: de mock bepaalt of ping lukt, zo test ik dat een verwachte "unreachable"
  geslaagd is en een onverwachte niet
- Rapport: geen mock nodig; ik maak zelf een run-object en lees het HTML-bestand na
- Invoke-NetDeploy: ik mock de fases zelf (niet Docker), want die hebben al eigen tests.
  Hier test ik de regie: volgorde, stoppen bij fouten, rollback.

**Geleerd**
- `Should -Invoke ... -Times 0 -Exactly` bewijst dat iets NIET gebeurde (bv. geen deployment na een validatiefout)
- Een mock kan een fout gooien (`throw`) om een mislukte fase na te bootsen
- `?` in `Should -BeLike` is een jokerteken voor één teken (datumscheidingsteken hangt af van de taalinstelling)

## 2026-12-31 – Integratietest 

**Gedaan**
- `tests/Integration.Tests.ps1`: rolt de voorbeeldtopologie echt uit in Docker, controleert de
  connectiviteit en ruimt alles weer op. In totaal nu 84 tests, allemaal geslaagd.

**Waarom**
- Feedback van de docent: één integratietest met echte containers
- De unit tests bewijzen dat elk onderdeel apart werkt (met mocks); de integratietest bewijst
  dat alles samen echt werkt
- Eigen labnaam `integration`: botst nooit met een lab dat ik zelf heb draaien
- `-Force -Cleanup`: de test laat de pc proper achter
- `-Tag 'Integration'`: apart te draaien, of over te slaan met `-ExcludeTag Integration`
- Draait Docker niet, dan wordt de test overgeslagen (`Set-ItResult -Skipped`) in plaats van te falen

**Getest**
- De integratietest alleen: geslaagd in ± 18 seconden, niets achtergebleven
- Alle tests samen: 84/84

## 2026-12-31 – README: installatie en gebruik

**Gedaan**
- README aangevuld met vereisten, installatie, snel starten, gebruik (alle parameters en commando's),
  het JSON-formaat, resultaten, tests en problemen oplossen

**Waarom**
- Feedback van de docent: de README moet uitleggen hoe je de tool installeert en gebruikt
- Iemand die de repo voor het eerst opent, moet zonder hulp een lab kunnen uitrollen

## 2027-01-01 – Vergelijking met Docker Compose en Containerlab (feedback docent)

**Gedaan**
- `docs/vergelijking.md`: vergelijking van NetDeploy met Docker Compose en Containerlab, met bronnen
- README: verwijzing naar de vergelijking onder "Probleemstelling" en `vergelijking.md` toegevoegd aan de projectstructuur

**Waarom**
- Feedback van de docent: wat doet mijn tool dat Docker Compose en Containerlab niet doen?
- Wat NetDeploy toevoegt: inhoudelijke validatie vóór de deployment, automatische routing,
  verwachte connectiviteit testen, rapport en rollback
- Ook opgenomen waar de andere tools sterker zijn, voor een eerlijke vergelijking

## Gedetailleerde bronvermelding 

**Gedaan**
- `docs/bronnen.md`: bronnen per onderwerp (Docker, netwerken, PowerShell, Pester), met per bron waarvoor ik ze gebruikt heb
- README: verwijzing naar `docs/bronnen.md`

**Waarom**
- De specifieke pagina's in plaats van algemene documentatiesites, zodat duidelijk is welke bron bij welk onderdeel hoort

**Getest**
- `Invoke-Pester ./tests -ExcludeTag Integration`: 83 geslaagd, integratietest overgeslagen


<!-- Sjabloon voor een nieuwe sessie:

## Datum – Titel

**Gedaan**
-

**Waarom**
-

**Problemen / vragen**
-

**Geleerd**
-

**Volgende stap**
-
-->
