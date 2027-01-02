# __PROJEKT__
<One sentence: what it is.> License: __SPDX__.

## Befehle
make build | lint | test | test-red | shipped | guard | docs-current | check | sums-add | acceptance | acceptance-red | e2e | audit | image | smoke | upgrade | scan
make check: Build, Lint, Tests, shipped, Pruefsummen der Abnahmetests, Waechter,
Nutzerdoku ohne Versionsmarker (docs-current); ohne die Abnahmetests selbst.
Vor jedem Commit prueft ein Hook: gitleaks und make check; bei Rot kein Commit. make hooks
richtet ihn ein (laeuft bei jedem Sitzungsstart). Nie umgehen. Roter Test zuerst: eigener
Commit nur mit Testdateien und Trailer "Expected-Red: <ID>". Ist er der letzte Commit
eines PR, faehrt die CI nur diesen Test (test-red, acceptance-red), und lint bleibt rot bis zum Fix.
Generierten Code mit stagen.
make sums-add: traegt neue Abnahmetests in acceptance/SHA256SUMS ein. Die Datei ist fuer Edit und Shell
gesperrt; ein geaenderter Abnahmetest bleibt rot, bis der Supervisor die Aenderung freigibt.
make shipped: rot, wenn ein npm-Paket aus devDependencies im ausgelieferten Bundle steckt; es gehoert
dann unter dependencies (SHIPPED im Makefile, ohne Bundler SHIPPED_NA mit Grund).

## Aufbau
<5-10 Zeilen: Verzeichnisse und ihre Verantwortung, Kernmodule>

## Regeln
- Einfachste Form, die die Anforderung erfuellt. Keine unbestellten Funktionen.
- Sicherheitsentscheidungen nur ueber die Kernmodule: <Liste>.
- Jede neue Quelldatei mit SPDX-Header.
- PR-Titel: type(scope): what, <= 128 Zeichen, Kern in den ersten 50, ohne IDs;
  IDs in die erste Zeile des PR-Texts.
- Tests entfernen GIT_* vor jedem git-Aufruf und schreiben nie in die git-Config.
- Code, Kommentare, Commits, PRs, Nutzerdoku: Englisch.
- Pruefungen nicht abschwaechen: make guard stoppt es; Ausnahme nur mit Trailer "Guard-Allow: <Grund>".
<!-- >>> no-image-only -->

## Gestreamte Skripte (.image = none)
- Aufruf: `curl -fsSL https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/raw/tag/<tag>/<pfad> | bash`;
  `main` nur zum Testen. Anonymes Lesen ist an; der Zielhost braucht die Root CA.
- Ganzer Inhalt in einer Funktion `main`; `main "$@"` ist die letzte Zeile. Ein
  abgebrochener Download fuehrt so nichts halb aus.
- `lib/` nie per `source` aus dem Dateisystem, sondern per `curl` ueber denselben Tag
  nachladen, z. B. `source <(curl -fsSL "$base/raw/tag/$tag/lib/x.sh")`.
- Jedes `*.sh` besteht shellcheck (CI-Job lint).
<!-- <<< no-image-only -->

## Stolperfallen
<wird in der Retro ergaenzt: je wiederkehrendem Fehler eine Zeile>
