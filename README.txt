========================================================================
LOKALES KI-PAKET (Strata + Open WebUI) - DOKUMENTATION
========================================================================

UEBERBLICK
----------
Dieses portable Paket richtet eine vollstaendig lokale KI-Umgebung auf
Windows ein - ohne Docker, ohne vorinstalliertes Python und ohne Git:
- Strata (Port 8080, nur lokal): Fuehrt das KI-Modell auf deiner GPU/CPU aus.
- Open WebUI (Port 3000, lokal & Heimnetz): Komfortable Chat-Oberflaeche
  fuer PC, Tablet, Smartphone oder weitere Laptops im selben Netzwerk.

Alle Downloads, Python-Umgebungen, Modelle, Caches, temporaere Dateien
und Chat-Daten landen ausschliesslich im gewaehlten Zielordner.


1. VORAUSSETZUNGEN (Standard-Windows 10/11 64-Bit)
--------------------------------------------------
- Aktueller NVIDIA-Grafikkartentreiber (z. B. RTX 4070 / 4080 / 5080)
- Mindestens 32 GB System-RAM (fuer 64 GB RAM wird automatisch ein
  groesseres 125B-MoE-Modell gewaehlt)
- Ausreichend freier Speicherplatz auf dem Ziellaufwerk (45-80 GB)
- Internetverbindung fuer die einmalige Einrichtung


2. INSTALLATION
---------------
1. Entpacke dieses ZIP-Archiv vollstaendig in einen beliebigen Ordner
   (z. B. D:\Lokale-KI) - nicht direkt aus der ZIP-Vorschau starten.
2. Mache einen Doppelklick auf "install.bat".
   (Bei einer Windows SmartScreen-Warnung: "Weitere Informationen" ->
   "Trotzdem ausfuehren".)
3. Bestaetige den Zielordner mit [Enter] oder gib einen eigenen Pfad ein.
   Das Skript prueft Hardware, Treiber, Speicherplatz und Visual C++
   automatisch und richtet Strata, das passende Modell und Open WebUI ein.


3. STARTEN & BEENDEN
--------------------
Starten:
1. Mache im Zielordner einen Doppelklick auf "start.bat".
2. Strata startet im Hintergrund (ohne eigenen Browser-Tab). Warte 1-3
   Minuten, bis das Modell in RAM/VRAM geladen ist.
3. Sobald Open WebUI bereit ist, oeffnet sich automatisch dein Browser
   unter http://localhost:3000.
4. Standardmaessig ist der anmeldefreie Single-User-Modus aktiv
   (WEBUI_AUTH=False): Du landest auf PC, Tablet und Laptop direkt im
   Chat ohne Registrierung oder Login. Alle Daten bleiben lokal im
   Unterordner "data\open-webui".

Beenden:
- Im schwarzen Hauptfenster Strg+C druecken (die anschliessende Windows-
  Rueckfrage "Batchvorgang abbrechen" kann beliebig mit J oder N bestaetigt
  werden). Open WebUI, das gestartete Strata-Fenster und temporaere Ordner
  in "tmp\" werden dabei immer sauber beendet bzw. aufgeraeumt.


4. NUTZUNG IM LOKALEN NETZWERK (TABLET, SMARTPHONE, ALTER LAPTOP)
-----------------------------------------------------------------
Die KI-Berechnung laeuft komplett auf dem PC mit der NVIDIA-Grafikkarte.
Andere Geraete im selben WLAN/LAN nutzen Open WebUI einfach im Browser
ohne Geschwindigkeitsverlust.

So richtest du den Netzwerk-Zugriff ein:
1. Starte "start.bat" auf dem NVIDIA-PC.
   Open WebUI lauscht automatisch auf allen Netzwerkschnittstellen
   (--host 0.0.0.0, Port 3000) und zeigt dir im Start-Fenster direkt die
   passende Netzwerk-Adresse an (z. B. http://192.168.178.42:3000).
2. Windows-Firewall freigeben (einmalig):
   - Einfacher Weg: Beim ersten Start blendet Windows ein Firewall-Popup
     ein -> Haken bei "Private Netzwerke" lassen und "Zugriff zulassen"
     klicken.
   - Manueller Weg (falls kein Popup erscheint oder Tablet nicht verbindet):
     Oeffne eine PowerShell als Administrator und fuehre aus:

     New-NetFirewallRule -DisplayName "Open WebUI (LAN)" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -Profile Private

   - Pruefe ausserdem unter Windows-Einstellungen -> Netzwerk und Internet,
     dass dein WLAN/LAN als "Privates Netzwerk" eingestuft ist.
3. Oeffne die angezeigte URL (http://<IP-ADRESSE>:3000) auf dem Tablet
   oder Laptop im Browser und chatte direkt los.

Tipps fuer den Heimnetz-Betrieb:
- Anmeldung / Mehrbenutzer-Modus bei Bedarf aktivieren:
  Im Standard (WEBUI_AUTH=False) teilen sich alle Geraete im WLAN denselben
  Chat-Verlauf ohne Passwort. Fuer getrennte Konten oder geteilte Netze
  setze in "config.env" einfach WEBUI_AUTH=True und starte neu.
  Hinweis: Beim Wechsel von True auf False muss die alte Datenbank
  "data\open-webui\webui.db" einmalig entfernt/umbenannt werden.
- Sicherheit: Strata bleibt strikt auf 127.0.0.1:8080 gebunden und ist
  aus dem Netzwerk nicht direkt erreichbar.
- Feste IP: Aktiviere im Router (z. B. Fritz!Box) fuer den NVIDIA-PC die
  Option "Diesem Netzwerkgeraet immer die gleiche IPv4-Adresse zuweisen",
  damit dein Lesezeichen auf dem Tablet dauerhaft gueltig bleibt.
- Ohne Firewall-Freigabe / Admin-Rechte: Alternativ kann ein kostenloses
  Mesh-VPN wie Tailscale auf PC und Tablet installiert werden.
- Hinweis zu HTTP: Chat, Bilder-Upload und PDF-Wissensdatenbanken laufen
  ueber http:// problemlos. Nur die Mikrofon-Spracheingabe wird von
  Browsern auf fremden Geraeten meist erst ueber https:// erlaubt.


5. PRAXIS-TIPPS & FEHLERBEHEBUNG
--------------------------------
- Schnellere Reaktionszeit in Open WebUI:
  Unter Admin-Panel -> Einstellungen -> Oberflaeche (Interface) kannst du
  die automatische Generierung von Chat-Titeln, Tags und Folgefragen
  deaktivieren. Dadurch entstehen keine kurzen Wartezeiten zwischen
  Nachrichten.
- Direkter Aufruf von Strata (http://localhost:8080):
  Falls du die eingebaute Strata-UI testen moechtest und nach einem
  API-Key gefragt wirst, trage unter About -> Settings den Key aus der
  config.env ein (Standard: sk-strata-lokal-geheim).
- Ordner verschieben / Deinstallation:
  Da alle Pfade dynamisch gesetzt werden und "start.bat" beim Start die
  Python-Umgebung (pyvenv.cfg) automatisch an den neuen Ort anpasst, kannst
  du den gesamten Zielordner jederzeit auf ein anderes Laufwerk verschieben.
  Zum vollstaendigen Deinstallieren loeschst du einfach diesen einen Ordner.
- Reparatur / Update:
  Du kannst "install.bat" jederzeit erneut auf demselben Zielordner
  ausfuehren. Deine persoenliche "config.env" bleibt dabei erhalten und
  bereits geladene Modelle werden weiterverwendet.
