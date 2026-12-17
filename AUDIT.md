# Code-Audit Plasmai, 17.12.2026, Stand 4a5f6cf9cf

## Urteil

Das Repo ist wartbar und seit dem letzten Audit besser geworden. Neun der zehn alten Funde sind behoben: Profile, Filmtage, Fahrten, Fehlertexte und Benachrichtigungen stehen jetzt je einmal und werden von Widget und App gemeinsam benutzt. Die größte Datei ist um 223 Zeilen kleiner. Was bleibt, sitzt vor allem in der Hauptansicht und ihren Rückfragen: Die sind in Widget und App noch doppelt gebaut und laufen an einigen Stellen sichtbar auseinander.

## Kennzahlen

| | letztes Audit | jetzt |
|---|---|---|
| Quelldateien | 351 | 378 |
| Einträge in der Bestandsliste | 59 | 58 |
| Größte Datei (Zeilen) | 2789 | 2566 (`contents/ui/main.qml`) |
| Längste Funktion (Zeilen) | 190 | 190 (Testhilfe, unverändert); im Programm 174 (`app/main.cpp`, unverändert) |

Dazu kommen wie beim letzten Mal vier ausgenommene Ordner.

## Funde

### 1. Die App verschweigt zwei Arten von Fehlern, die das Widget meldet
Lehnt der Server ein neues Projekt, eine neue Tätigkeit oder einen neuen Kunden ab, sagt die App nichts. Das Widget zeigt den Fehler und wählt ein neues Projekt oder eine neue Tätigkeit gleich aus; auch das Auswählen fehlt in der App. Ebenso bleibt in der App still, wenn die Beschreibung des laufenden Eintrags nicht gespeichert werden konnte. Der Grund ist derselbe: Die gemeinsame Schicht meldet diese Fehler nicht auf dem üblichen Weg, jede Oberfläche muss selbst daran denken. Das trifft jede weitere Oberfläche und jede neue Seite mit diesen Dialogen. Vorschlag: Beide Fehler über die gemeinsame Fehlermeldung schicken, die alle Oberflächen schon anzeigen, und das Auswählen des Neuen einmal gemeinsam lösen. Aufwand klein, Risiko gering (die gemeinsame Schicht hat Tests). Beleg: `contents/ui/session/SessionEntries.qml:133`, `contents/ui/main.qml:698`, `app/qml/FilmDayPage.qml:93`, `app/qml/ManualEntryPage.qml:141`, `app/qml/TimerPage.qml:933`, `contents/ui/session/SessionTimer.qml:388`, `contents/ui/main.qml:587`, `app/qml/main.qml:220`

### 2. Widget und App blenden die Reststunden der Woche verschieden ein
Ist eine ganze Woche frei (Feiertage, Urlaub), zeigt das Widget trotzdem „diese Woche noch“, die App blendet es aus. Das Widget entscheidet nach dem vollen Wochenziel, die App nach dem gekürzten, obwohl die Reststunden selbst überall mit dem gekürzten gerechnet werden. Wer am Wochenziel etwas ändert, muss jede Stelle einzeln finden. Vorschlag: Überall das gekürzte Ziel verwenden und das volle nicht mehr nach außen geben. Das ändert die Anzeige im Widget, der Eigentümer sollte es kurz bestätigen. Aufwand klein, Risiko gering (die Berechnung hat Tests, die Anzeige nicht). Beleg: `contents/ui/TimerCard.qml:266`, `contents/ui/TimerCardKante.qml:312`, `contents/ui/main.qml:1044`, `app/qml/TimerPage.qml:75`, `app/qml/TimerPage.qml:531`, `contents/ui/session/SessionTotals.qml:34`

### 3. Es gibt wieder Code, den nichts braucht
Vier Anzeigefunktionen ruft niemand auf. Eine ganze Kette im Widget, die Ausschnitte im Tagesverlauf neu berechnen soll, wird nie angestoßen. Dazu kommen ein Schalter der Balkendiagramme ohne Wirkung, ein Signal ohne Empfänger und eine leere Einbindung sowie drei Werte zum Wochenziel, die die Statistik entgegennimmt und nicht benutzt. Eine Funktion zum Ändern von Einträgen und die Datei für die geplanten Ansichten benutzen nur Tests. Das meiste hat das letzte Audit übersehen. Solcher Code muss bei jeder Änderung am Widget mitgelesen werden und täuscht Wege vor, die es nicht gibt. Vorschlag: Entfernen. Nur bei der Datei für die geplanten Ansichten entscheidet der Eigentümer, weil sie im Fahrplan steht. Aufwand klein, Risiko gering. Beleg: `app/qml/main.qml:304`, `contents/ui/ActivityListRow.qml:329`, `contents/ui/DaySparkline.qml:156`, `contents/ui/SearchableCombo.qml:110`, `contents/ui/main.qml:1402`, `contents/ui/main.qml:1435`, `contents/ui/TimerCard.qml:180`, `contents/ui/BarChart.qml:17`, `contents/ui/ProjectActivityPickers.qml:38`, `app/qml/ConnectionPage.qml:7`, `contents/ui/StatsView.qml:24`; nur von Tests benutzt: `contents/ui/session/SessionEntries.qml:52`, `contents/code/layouts.js:46`

### 4. Das Bearbeitungsformular steht in beiden Timer-Karten des Widgets wortgleich
Die Karte im Systemstil und die im Kante-Stil enthalten dasselbe Formular mit rund 40 gleichen Zeilen, dazu dieselben Knöpfe zum Fortsetzen und Starten. Jedes neue Feld am laufenden Eintrag muss zweimal eingebaut werden. Vorschlag: Formular und Knopfreihe je als einen Baustein herauslösen, den beide Karten einsetzen. Aufwand klein, Risiko gering bis mittel (beide Stile nach dem Umbau ansehen). Beleg: `contents/ui/TimerCard.qml:281`, `contents/ui/TimerCardKante.qml:188`, `contents/ui/TimerCard.qml:331`, `contents/ui/TimerCardKante.qml:238`

### 5. Die Rückfragen vor Stoppen, Löschen, Wechseln und Teilen gibt es doppelt
Widget und App haben je eigene Dialoge, und sie verhalten sich verschieden. Beim Teilen prüft das Widget die Uhrzeit, bevor man bestätigen kann; die App meldet eine falsche Zeit erst danach und berechnet den Vorschlag selbst. Beim Löschen nennt das Widget den Eintrag, die App fragt nur „Wirklich löschen?“. Jede Änderung an einer Rückfrage kostet damit doppelte Arbeit. Vorschlag: Texte, Prüfung und Vorschlagszeit in die gemeinsame Schicht legen und die Dialoge aus den beiden übergroßen Dateien in eigene Dateien ziehen. Aufwand mittel, Risiko mittel (die Prüfung hat Tests, die Dialoge kaum). Beleg: `contents/ui/main.qml:1448`, `contents/ui/main.qml:1624`, `contents/ui/main.qml:1657`, `contents/ui/main.qml:1697`, `app/qml/TimerPage.qml:826`, `app/qml/TimerPage.qml:854`, `app/qml/TimerPage.qml:888`, `app/qml/TimerPage.qml:906`

### 6. Eine neue Anzeige-Einstellung muss an rund zehn Stellen von Hand eingetragen werden
Allein die Einstellungsseite „Anzeige“ führt einen Schalter an fünf Stellen: anlegen, speichern, übernehmen und zweimal laden. Dazu kommen die gemeinsame Liste, die Vorgaben und eine lange Namensliste für die übrigen Seiten. Dort fehlen bereits vier Einträge, darunter „Fahrten zeigen“ und „Anzeige der laufenden Zeit“, obwohl die Datei laut eigener Beschreibung alle aufführen muss, damit Plasma keine Warnungen protokolliert. Vorschlag: Speichern und Laden auf der Seite aus einer Tabelle „Einstellung und Bedienelement“ ableiten und einen Test ergänzen, der die Namenslisten mit der Plasma-Konfiguration vergleicht. Aufwand klein bis mittel, Risiko mittel (die Seite hat einen eigenen Test im Plasma-Betrachter). Beleg: `contents/ui/config/ConfigDisplay.qml:94`, `:217`, `:247`, `:283`, `:406`, `contents/ui/config/ConfigPage.qml:50`, `contents/config/main.xml:117`, `:122`, `:161`, `contents/config/main.xml:178`, `contents/code/sharedConfig.js:45`

### 7. Jede Seite lädt die Tätigkeiten zum gewählten Projekt selbst
Die Auswahlfelder für Projekt und Tätigkeit sind gemeinsam, das Nachladen der Tätigkeiten nicht. Widget und App lösen es an mindestens sechs Stellen einzeln, teils mit eigenem Schutz gegen späte Antworten. Beim Öffnen von „Neue Tätigkeit“ legt die App sogar zunächst die Projektliste in das Tätigkeitsfeld. Das fällt nur deshalb nicht auf, weil das Feld bis zur Projektwahl gesperrt ist. Jede neue Seite mit dieser Auswahl muss das nachbauen. Vorschlag: Der gemeinsame Auswahlbaustein lädt die Tätigkeiten selbst. Aufwand mittel, Risiko gering bis mittel (die Auswahl hat Tests). Beleg: `contents/ui/main.qml:1063`, `contents/ui/main.qml:1108`, `app/qml/ManualEntryPage.qml:41`, `app/qml/ManualEntryPage.qml:116`, `app/qml/FilmDayPage.qml:51`, `app/qml/TimerPage.qml:85`, `app/qml/TimerPage.qml:104`, `app/qml/TimerPage.qml:509`, `app/qml/TimerPage.qml:665`

### 8. Was einen Dienst ausmacht, steht an mehreren Stellen
Es gibt eine zentrale Beschreibung je Dienst mit Beispieladresse und Bezeichnung des Schlüssels. Der Einrichtungsassistent nutzt sie, die Einstellungsseite des Widgets hat dagegen eigene Fallunterscheidungen, und die App schreibt bei jedem Dienst „API Token“, auch wo er „API-Schlüssel“ heißt. Ein neuer oder geänderter Dienst muss deshalb an mehreren Stellen nachgezogen werden. Ein Feld der zentralen Beschreibung liest niemand. Vorschlag: Beide Seiten aus der zentralen Beschreibung speisen und das unbenutzte Feld streichen. Aufwand klein, Risiko gering. Beleg: `contents/code/timeTracker.js:29`, `contents/code/timeTracker.js:31`, `contents/code/timeTracker.js:57`, `contents/ui/SetupWizard.qml:678`, `contents/ui/config/ConfigConnection.qml:69`, `contents/ui/config/ConfigConnection.qml:87`, `app/qml/ConnectionPage.qml:291`

### 9. Zwei kleine Bausteine sind kopiert statt geteilt
Die beiden Balkendiagramme enthalten rund 65 gleiche Zeilen für Achse, Beschriftung und Gitter. In der App steht das Verschieben des Eingabefelds über die Bildschirmtastatur auf drei Seiten, einmal davon mit anderem Verhalten. Eine Korrektur an Achse oder Tastatur muss man mehrfach machen und vergisst leicht eine Stelle. Vorschlag: Je einen gemeinsamen Baustein anlegen. Aufwand klein (zwei PRs), Risiko gering; die Tastatur muss auf einem Telefon geprüft werden. Beleg: `contents/ui/BarChart.qml:42`, `contents/ui/StackedBarChart.qml:76`, `app/qml/ConnectionPage.qml:142`, `app/qml/ManualEntryPage.qml:64`, `app/qml/TimerPage.qml:141`

### 10. Die übergroßen Dateien schrumpfen nur langsam
Die Bestandsliste hat 58 statt 59 Einträge. Die Timer-Seite der App und die Berechnung des Wochendiagramms sind unverändert groß. Änderungen an diesen Dateien bleiben schwer zu überblicken. Es gibt natürliche Trennstellen: beim Widget und bei der Timer-Seite die Rückfragen (Fund 5), bei der Kimai-Anbindung die Anfragen an Erweiterungen, womit sie unter die Grenze fiele, beim Filmtag der Block für Zulagen und beim Wochendiagramm drei Rechenschritte. Vorschlag: Mit Fund 5 beginnen, dann die Kimai-Anbindung teilen; den Rest nur, wenn die Datei ohnehin geändert wird. Aufwand groß (mehrere PRs), Risiko gering bis mittel (Anbindung und Statistik haben Tests). Beleg: `structure.baseline`, `contents/ui/main.qml` (2566 Zeilen), `contents/code/kimaiApi.js` (1180), `contents/ui/FilmDayView.qml` (1093), `app/qml/TimerPage.qml` (1002), `contents/code/statsData.js` (`weeklyHourTimeline`, 163)

## Seit dem letzten Audit

Stand der zehn Funde vom 17.11.2026, jeweils am Code geprüft:

1. **Filmtag und Fahrten doppelt angebunden: behoben.** Widget und App benutzen dieselbe Anbindung (`contents/ui/FilmDayBinding.qml`, `TripSheetBinding.qml`). Ein Rest ist bekannt und steht im Fahrplan: Fahrtvorschläge reichen im Widget 14 Tage zurück, in der App unbegrenzt (`ROADMAP.md:121`).
2. **Profile bearbeiten doppelt: behoben.** Beide Seiten nutzen `ProfileFormModel.qml` und dieselben Testtexte. Die Knöpfe für den Zugangsschlüssel haben weiterhin je Seite einen eigenen Ablauf.
3. **Benachrichtigungen doppelt: behoben.** Entscheidung und Texte stehen einmal (`contents/code/notices.js`, `SessionReminders.qml`, `EntryTexts.qml`).
4. **Regel für Fehlertexte mehrfach: behoben.** Sie steht einmal in `ApiErrors.withServer`. Dass manche Fehler gar nicht gemeldet werden, ist Fund 1.
5. **Auswahl von Projekt und Tätigkeit mehrfach: behoben.** Das Vorauswählen liegt in `ProjectActivityPickers.qml`. Offen ist das Laden der Tätigkeiten (Fund 7).
6. **Toter Code: behoben.** Die damals genannten Funktionen und Einbindungen sind weg. Andere, damals übersehene Reste nennt Fund 3.
7. **Umwege an der Dienste-Schicht vorbei zu Kimai: behoben.** Anfragen an Erweiterungen laufen über die gemeinsame Schicht. Direkt eingebunden sind nur noch Hilfsfunktionen ohne eigene Anfrage.
8. **Umrechnung von Zeiten mehrfach: behoben.** Speichern und Ändern nutzen `TimesheetFields.timeFields`.
9. **Wartende Offline-Änderungen nicht an den Server gebunden: behoben.** Jede Änderung trägt jetzt Server und Konto; fremde werden zurückgehalten und angezeigt (`contents/code/offlineOwner.js`).
10. **Übergroße Dateien: zum Teil behoben.** Das Widget ist von 2789 auf 2566 Zeilen geschrumpft, die Kimai-Anbindung von 1269 auf 1180, der Filmtag von 1154 auf 1093. Die Timer-Seite der App und das Wochendiagramm sind unverändert. Weiter als Fund 10.
