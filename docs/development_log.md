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
