# NetDeploy – Het JSON-bestand
 
Een NetDeploy-topologie wordt beschreven in één JSON-bestand. Dit document beschrijft alle velden en de controles die `Test-NetDeployConfig` (en dus ook `Invoke-NetDeploy`) uitvoert.
 
## Voorbeeld en velden
 
Volledig voorbeeld: [`examples/basic-two-routers.json`](../examples/basic-two-routers.json)
(vier netwerken, twee routers, drie hosts, drie testen).
 
```json
{
  "name": "basic-lab",
  "networks": [
    { "name": "lan1",    "subnet": "10.10.1.0/24" },
    { "name": "transit", "subnet": "10.10.12.0/24" }
  ],
  "routers": [
    {
      "name": "R1",
      "interfaces": [
        { "network": "lan1",    "ip": "10.10.1.254" },
        { "network": "transit", "ip": "10.10.12.11" }
      ],
      "routes": [
        { "destination": "10.10.2.0/24", "nextHop": "10.10.12.12" }
      ]
    }
  ],
  "hosts": [
    { "name": "PC1", "network": "lan1", "ip": "10.10.1.10", "gateway": "10.10.1.254" }
  ],
  "tests": [
    { "source": "PC1", "target": "PC2",     "expect": "reachable" },
    { "source": "PC1", "target": "Server1", "expect": "unreachable" }
  ]
}
```
 
| Veld | Betekenis |
|---|---|
| `name` | naam van het lab; Docker-namen worden `nd-<name>-<onderdeel>` in kleine letters |
| `image` | optioneel; standaard `nicolaka/netshoot:latest`. Kan ook per router of host |
| `networks` | per netwerk een `name` en een `subnet` in CIDR-notatie |
| `routers` | per router een `name`, `interfaces` (elk een `network` en `ip`) en optioneel `routes` (elk een `destination` en `nextHop`) |
| `hosts` | per host een `name`, `network`, `ip` en optioneel een `gateway` |
| `tests` | per test een `source`, een `target` (naam van een host of router) of `targetIp`, en `expect`: `reachable` of `unreachable` |
 
Ontbreekt `routers`, `hosts` of `tests`, dan wordt dat een lege lijst.
Is het `target` een router, dan wordt het IP van zijn eerste interface gepingd.
Een host zonder `gateway` kan enkel zijn eigen netwerk bereiken.
 
## Wat de validator controleert
 
| Controle | Voorbeeld van een fout |
|---|---|
| Netwerken gedefinieerd | geen netwerken in `networks` |
| Unieke namen | twee netwerken, of een router en een host, met dezelfde naam |
| Geldige subnetnotatie | `10.10.1.5/24` is geen netwerkadres; prefix moet tussen /1 en /30 liggen |
| Overlappende subnetten | `10.20.1.0/24` en `10.20.1.128/25` |
| Verwijzingen naar niet-bestaande netwerken | een host in netwerk `lan99` dat niet bestaat |
| Hosts binnen hun subnet | host met IP buiten zijn subnet, of het netwerk-, broadcast- of `.1`-adres |
| Host-gateway geldig | gateway buiten het subnet, of geen IP van een routerinterface |
| Ontbrekende interfaceconfiguratie | router zonder interfaces, of interface zonder `network` of `ip` |
| Router verwijst naar niet-bestaand netwerk | routerinterface in een onbestaand netwerk |
| Routerinterface binnen toegewezen subnet | routerinterface met IP buiten het subnet, of het netwerk-, broadcast- of `.1`-adres |
| Dubbele IP-adressen | twee hosts met hetzelfde IP |
| Dubbele IP-adressen op routerinterfaces | twee routerinterfaces met hetzelfde IP |
| Routes naar onbestaande next hops | next hop bestaat niet, of ligt niet in een netwerk waarop de router aangesloten is |
| Connectiviteitstesten geldig | onbestaande bron of doel, of `expect` is niet `reachable`/`unreachable` |
 
Het `.1`-adres van elk subnet is niet toegelaten, omdat Docker dat zelf gebruikt als gateway.
 
[`examples/invalid-config.json`](../examples/invalid-config.json) bevat bewuste fouten en toont 9 validatiefouten.
 
Terug naar de [README](../README.md).