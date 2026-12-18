# __PROJEKT__
<One sentence: what it is.> License: __SPDX__.

## Befehle
make build | lint | test | acceptance | e2e | audit | image
Vor jedem Commit: make lint test. Generierten Code mit stagen.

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
- Tests nie abschwaechen oder loeschen, um gruen zu werden.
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
