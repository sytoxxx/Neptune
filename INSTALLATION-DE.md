# Neptune von GitHub installieren

[English installation guide](INSTALLATION.md) · [Fehlerbehebung auf Englisch](TROUBLESHOOTING.md)

Neptune wird als Quellcode bereitgestellt. Xcode erstellt und signiert die Apps für deine eigenen Geräte. Du kannst zuerst im Simulator starten. Dafür brauchst du keine Signierung.

## 1. Voraussetzungen prüfen

| Voraussetzung | Was du brauchst |
|---|---|
| Mac | Einen Mac mit Apple-Chip. Öffne das Apple-Menü und wähle **Über diesen Mac**. |
| macOS und Xcode | Getestet wurde Xcode 27.2. Laut Apple braucht diese Version macOS Tahoe 26.6 oder neuer. Falls dein iPhone oder deine Watch bereits eine neuere OS-Version hat, prüfe, welche Xcode-Version sie unterstützt. [Apple-Kompatibilitätstabelle](https://developer.apple.com/xcode/system-requirements) |
| Speicherplatz | Plane als Richtwert etwa 35 GB freien Speicher für Xcode, Builds und beide Simulator-Laufzeiten ein. Prüfe **Systemeinstellungen → Allgemein → Speicher** und die von Xcode angezeigten Downloadgrößen. |
| iPhone und Watch | Neptune setzt mindestens iOS 17 und watchOS 10 voraus. Die konkreten Geräte müssen auch miteinander koppelbar sein. Lege ein USB-Kabel bereit, das Daten überträgt. |
| Konten | Ein GitHub-Konto mit Zugriff auf das private Repository. Für echte Geräte brauchst du außerdem einen Apple Account. Ein kostenloses Personal Team reicht für die Installation auf eigenen Geräten. |
| Git | Gib für die Terminal-Variante `git --version` ein. Falls macOS die Installation der Befehlszeilenwerkzeuge anbietet, bestätige sie. Alternativ kannst du `xcode-select --install` ausführen oder GitHub Desktop bzw. die ZIP-Datei verwenden. |

## 2. Einladung annehmen und Projekt herunterladen

1. Bitte den Repository-Inhaber, deinen genauen GitHub-Benutzernamen einzuladen. Melde dich im Browser mit diesem Konto an, öffne die Einladung aus E-Mail oder GitHub-Benachrichtigungen und nimm sie an. Prüfe anschließend, ob du die Dateien unter [sytoxxx/Neptune](https://github.com/sytoxxx/Neptune) sehen kannst.
2. Wähle eine der folgenden Download-Varianten.

### Terminal

Öffne **Programme → Dienstprogramme → Terminal**. Falls `gh --version` fehlschlägt, installiere [GitHub CLI](https://cli.github.com/). Wenn Homebrew bereits installiert ist, geht das mit `brew install gh`. Der Anmeldebefehl öffnet den Browser. Verwende das GitHub-Konto, das die Einladung angenommen hat.

```bash
gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git
gh auth status
mkdir -p ~/Developer
cd ~/Developer
git clone https://github.com/sytoxxx/Neptune.git
cd Neptune
open Neptune.xcodeproj
```

Hat dir der Inhaber eine Release-Version genannt, finde den Tag unter **Releases**. Führe für genau diese Version im Projektordner `git fetch --tags` und `git switch --detach TAG` aus. Ersetze `TAG` durch den Versionsnamen. Mit `git switch main` wechselst du zurück auf den Entwicklungszweig.

### GitHub Desktop

Installiere [GitHub Desktop](https://desktop.github.com/) und melde dich bei GitHub.com an. Wähle **File → Clone Repository → URL**, füge `https://github.com/sytoxxx/Neptune.git` ein, wähle einen lokalen Ordner und klicke **Clone**. Öffne den angelegten Ordner im Finder und doppelklicke auf **Neptune.xcodeproj**. [GitHub-Anleitung zum Klonen](https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository)

### ZIP-Datei

Öffne die Repository-Seite und wähle **Code → Download ZIP**. Für eine bestimmte Version verwende **Source code (zip)** auf ihrer Release-Seite. Doppelklicke im Ordner Downloads auf die ZIP-Datei, verschiebe den entpackten Ordner an einen leicht auffindbaren Ort und öffne dort **Neptune.xcodeproj**. Lade für jedes Update ein neues ZIP herunter. [GitHub-Anleitung zu Quellcode-Archiven](https://docs.github.com/en/repositories/working-with-files/using-files/downloading-source-code-archives)

## 3. Xcode installieren und im Simulator starten

1. Installiere Xcode aus dem Mac App Store oder lade die gewünschte Version unter [Apple Developer Downloads](https://developer.apple.com/download/all/) herunter. Öffne Xcode und schließe die Einrichtung beim ersten Start ab.
2. Öffne **Xcode → Settings → Components** und installiere die iOS-Simulator-Laufzeit. Installiere dort auch watchOS, wenn du den Watch-Simulator nutzen willst.
3. Öffne **Neptune.xcodeproj**. In der Symbolleiste bestimmt das Schema, was Xcode baut. Das Ziel bestimmt, wo es läuft. Wähle **Neptune** und einen iPhone-Simulator. Starte die App mit **Product → Run** (⌘R). Für die Watch wählst du **Neptune Watch** und einen Watch-Simulator.
4. Zur Kontrolle kannst du im Ordner mit der Projektdatei folgende Befehle ausführen.

```bash
xcodebuild -version
xcodebuild -list -project Neptune.xcodeproj
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Neptune.xcodeproj -scheme 'Neptune Watch' -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
swift test
```

Wenn Terminal eine andere Xcode-Version verwendet, setze für den jeweiligen Befehl `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` davor. Passe den Pfad an, falls die gewünschte Xcode-Kopie woanders liegt.

## 4. Beide Apps signieren

1. Öffne **Xcode → Settings → Accounts** und füge deinen Apple Account hinzu. Bei einem kostenlosen Konto erscheint dein **Personal Team**.
2. Öffne mit ⌘1 den Project Navigator und klicke auf das blaue Projektsymbol **Neptune**. Wähle im Editor unter **PROJECT** den Eintrag **Neptune**. Öffne **Build Settings**, stelle den Filter auf **All** und suche nach `NEPTUNE_BUNDLE_ID`.
3. Doppelklicke auf den Wert `com.example.neptune` und ersetze ihn durch eine eindeutige ID, die du beibehältst, zum Beispiel `com.deinname.neptune` mit einem eigenen Namensbestandteil. Klappe die Einstellung bei Bedarf auf. **Debug** und **Release** sollen denselben Wert haben.
4. Wähle unter **TARGETS** zuerst **Neptune → Signing & Capabilities**. Aktiviere **Automatically manage signing** und wähle dein Personal Team. Wiederhole das bei **Neptune Watch** mit demselben Team.
5. Prüfe die IDs. Die iPhone-App verwendet die Basis-ID. Die Watch-App ergänzt `.watchkitapp`. Ihr `WKCompanionAppBundleIdentifier` ist genau die Basis-ID. Xcode leitet diese Werte bereits aus der gemeinsamen Einstellung ab.

## 5. Auf dem iPhone installieren

1. Entsperre das iPhone und verbinde es per Datenkabel mit dem Mac. Bestätige **Diesem Computer vertrauen?** auf dem iPhone und gib den Gerätecode ein. Folge gegebenenfalls den Kopplungsschritten unter **Xcode → Window → Device Hub**. In älteren Xcode-Versionen heißt das Fenster **Devices and Simulators**.
2. Wenn Xcode den Entwicklermodus verlangt, öffne auf dem iPhone **Einstellungen → Datenschutz & Sicherheit → Entwicklermodus**. Aktiviere ihn, starte das Gerät neu und bestätige anschließend. Fehlt der Schalter, beginne zunächst in Xcode mit dem Koppeln des Geräts.
3. Wähle das Schema **Neptune** und dein iPhone anhand seines Namens in der Symbolleiste. Starte mit ⌘R. Bei einem Fehler öffne den Issue Navigator und lies die erste Fehlermeldung. Falls das iPhone zur Bestätigung des Entwicklers auffordert, folge der Meldung. Bei entsprechendem Hinweis findest du das Profil unter **Einstellungen → Allgemein → VPN und Geräteverwaltung**.
4. Prüfe, ob Neptune auf dem Home-Bildschirm erscheint und sich öffnen lässt. [Apple-Anleitung zum Entwicklermodus](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)

## 6. Auf der Apple Watch installieren

1. Prüfe in der iPhone-App **Watch**, ob die Apple Watch gekoppelt ist. Halte sie in der Nähe, entsperrt und aktiv. Schalte WLAN und Bluetooth ein.
2. Starte bei Bedarf die Watch-Kopplung im **Device Hub** von Xcode. Bestätige Vertrauensdialoge auf beiden Geräten. Aktiviere auf der Watch unter **Einstellungen → Datenschutz & Sicherheit → Entwicklermodus** den Entwicklermodus und bestätige nach dem Neustart.
3. Öffne nach der iPhone-Installation auf dem iPhone **Watch → Meine Watch → Verfügbare Apps**. Wenn Neptune dort erscheint, tippe auf **Installieren**. Falls es fehlt, wähle in Xcode das Schema **Neptune Watch** und die benannte Watch als Ziel, dann ⌘R.
4. Öffne Neptune aus der App-Liste der Watch. Prüfe den Tab **Watch** in Neptune auf dem iPhone und sende zunächst ein Testdokument ohne persönliche Daten. [Apple-Anleitung zur Gerätekopplung](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub)

## 7. Erste Schritte

1. Öffne **Library → Add → Import from Files** in Neptune und wähle eine PDF-, PNG- oder JPEG-Datei. Nutze **Import Photo** für Bilder aus der Fotomediathek. Dateien dürfen höchstens 150 MiB groß sein. Für PDFs gelten maximal 200 Seiten. Verschlüsselte PDFs werden abgewiesen.
2. Tippe auf das Dokument für die Vorschau und wähle **Send to Apple Watch**. Das System plant die Übertragung. Prüfe den Status im Tab **Watch**. Öffne das Dokument auf der Watch, sobald sie den Empfang bestätigt und es dort erschienen ist.
3. Nutze die Seitentasten zum Blättern, die Digital Crown zum Zoomen und ziehe mit dem Finger, um die Seite zu verschieben. Doppeltippen ändert die Zoomstufe. Im Viewer kannst du Helligkeit und Kontrast anpassen. Empfangene Dokumente lassen sich offline öffnen.
4. Prüfe die Datenschutzeinstellungen und die Auslöser auf deinen Geräten. Bei ausgeblendetem Inhalt zeigt Neptune die Privatsphäre-Uhr. Tippe auf **Show Document**, wenn es verfügbar ist. [Geräte-Testcheckliste](TESTING.md#physical-device-acceptance-checklist-not-yet-executed)

## 8. Updates und Neu-Signierung

Behalte das Signing-Team und die Bundle-ID bei. Installiere neue Builds über die bestehende App. Bewahre wichtige Originale separat auf, da Neptune seine Bibliothek aus System-Backups ausschließt. Beim Löschen der App können ihre Daten verloren gehen.

Beende Xcode vor dem Update und prüfe in deinem Git-Klon die lokalen Änderungen. Wenn deine Signing-Einstellungen die Projektdatei geändert haben, lege sie mit einem benannten Stash vorübergehend ab.

```bash
cd ~/Developer/Neptune
git status --short
git diff -- Neptune.xcodeproj/project.pbxproj
```

Verwende den Stash-Befehl nur, wenn der Diff deine lokalen Signing-Änderungen zeigt. Prüfe vor dem Update, ob Git einen neuen Stash bestätigt.

```bash
git stash push -m "Neptune local signing" -- Neptune.xcodeproj/project.pbxproj
```

```bash
git switch main
git pull --ff-only origin main
```

Falls du einen Stash gespeichert hast, suche den Eintrag „Neptune local signing“ mit `git stash list` und wende ihn mit `git stash apply 'stash@{N}'` an. Ersetze `N` durch seine Nummer. Öffne anschließend `open Neptune.xcodeproj`.

Wenn beim Anwenden ein Konflikt entsteht, behalte den Stash, prüfe `git status` und trage nach Auflösung des Konflikts deine Signing-Werte wieder in Xcode ein. Team-ID und Provisioning-Dateien bleiben lokal. Bei einem ZIP-Update entpackst du eine neue Kopie und stellst darin dieselben Signing-Werte ein. Führe das iPhone-Schema und bei Bedarf das Watch-Schema erneut aus.

Das kostenlose Provisioning endet nach sieben Tagen. Verbinde die Geräte erneut und installiere die Apps mit unveränderter Identität über Xcode. Apple begrenzt das Personal Team außerdem auf drei registrierte Geräte, drei Apps je Gerät und zehn aktive App-IDs. Geräteeinträge und App-IDs laufen ebenfalls nach sieben Tagen ab. Für TestFlight ist eine kostenpflichtige Mitgliedschaft erforderlich. [Apple Personal Team](https://developer.apple.com/help/account/basics/about-your-developer-account)
