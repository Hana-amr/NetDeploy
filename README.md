# NetDeploy

NetDeploy is een PowerShell-framework dat een netwerktopologie beschrijft in een JSON-bestand,
die topologie **valideert**, **uitrolt in Docker**, **routing configureert**, **connectiviteit test**
en de resultaten in een **HTML-rapport** zet.

## Probleemstelling

Bij het bouwen van netwerklabs moeten studenten en netwerkbeheerders vaak dezelfde stappen herhalen:
netwerken aanmaken, systemen verbinden, routing configureren en controleren of alles werkt.

Tools zoals Docker Compose en Containerlab kunnen containers uitrollen, maar controleren niet
automatisch of een topologie logisch correct is opgebouwd en werkt zoals verwacht.
Configuratiefouten worden daardoor pas tijdens het testen ontdekt.

## Oplossing

De gebruiker beschrijft de topologie (netwerken, routers, hosts en verwachte connectiviteit)
in een JSON-bestand en voert één PowerShell-commando uit. NetDeploy doorloopt dan automatisch:

1. Configuratiebestand inlezen
2. Configuratie valideren (stopt bij fouten)
3. Docker-netwerken aanmaken
4. Containers deployen (hosts en Linux-routers)
5. Routing configureren (IP-forwarding en statische routes)
6. Connectiviteit testen en vergelijken met de verwachtingen
7. HTML-rapport genereren

## Functionaliteiten

- JSON-configuratiebestand inlezen
- Validatie van netwerkconfiguraties
- Detectie van dubbele IP-adressen
- Detectie van overlappende subnetten
- Deployment van Docker-netwerken
- Deployment van hosts en meerdere Linux-routercontainers
- Configuratie van IP-adressen
- Configuratie van statische routing tussen meerdere routercontainers
- Automatische connectiviteitstesten
- Logging
- HTML-rapportering
- Pester unit tests
- Opruimen van de uitgerolde omgeving

## Mogelijke Uitbreidingen

- Ondersteuning voor dynamische routingprotocollen
- Geautomatiseerde controle van routingtabellen
- Genereren van netwerkdiagrammen
- DNS-services binnen de topologie
- GitHub Actions voor automatische testing
- Uitgebreidere rapportering met statistieken
- Complexere voorbeeldtopologieën

## Projectstructuur

```
NetDeploy/
├── Public/             commando's voor de gebruiker
├── Private/            interne componenten (parser, validator, deployer, ...)
├── tests/              Pester-tests
├── examples/           voorbeeldtopologieën (JSON)
├── docs/
│   ├── checklist.md          voortgang
│   └── development_log.md    ontwikkellogboek
|   └── research.md           onderzoek en experimenten  
├── .gitignore
├── NetDeploy.psd1      module-manifest
├── NetDeploy.psm1      laadt alle functies
└── README.md
```

## Vereisten

- PowerShell 7+
- Docker Desktop (Linux-containers)
- Pester 5 (voor de tests)

## Planning

| Datum | Fase |
|---|---|
| do 3/12 | Fundament: structuur, JSON-formaat, NET_ADMIN-experiment |
| do 10/12 | Inlezen en valideren |
| do 17/12 | Deployen en routing |
| kerstvakantie | Testen, rapportering, centraal commando |
| do 7/1 | Volledige demo en feedback |
| 12–13/1 | Verdediging |

## Bronnen

- [PowerShell-documentatie (Microsoft Learn)](https://learn.microsoft.com/en-us/powershell/scripting/overview)
- [Docker-documentatie](https://docs.docker.com/get-started/docker-overview/)
- [Pester-documentatie](https://pester.dev/docs/quick-start)
- [JSON](https://www.json.org/json-en.html)
- [netshoot (troubleshooting-container)](https://github.com/nicolaka/netshoot)
