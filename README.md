<img src="assets/icon.svg" width="64" height="64" alt="">

# WoWChat Forever

WoWChat Forever ergänzt den Chat von WoW Forever 1.60.1 um **Gruppe** und **Gilde**. Eine rote Zahl zeigt ungelesene Nachrichten an. Beim Öffnen des Tabs verschwindet sie.

## Mit WowUp installieren

Solange das Repository privat ist, benötigt WowUp GitHub-Zugriff. Trage unter [Einstellungen → Addons → Persönliches GitHub-Zugriffstoken](https://wowup.io/guide/options/addons) ein Token mit [Lesezugriff auf den Repository-Inhalt](https://docs.github.com/en/rest/releases/releases#list-releases) ein.

1. Wähle in WowUp **WoW Forever** und öffne **Addons installieren → Mit URL installieren**.
2. Füge `https://github.com/hilman2/wowchat-forever` ein. Über diesen [Repository-Link kann WowUp nach Updates suchen](https://wowup.io/guide/get-addons/overview).
3. Klicke auf **Importieren** und dann auf **Installieren**. Starte WoW neu.

## Von Hand installieren

1. Lade das ZIP mit der Endung `-forever.zip` aus dem [aktuellen Release](https://github.com/hilman2/wowchat-forever/releases/latest) herunter.
2. Schließe WoW und entpacke das ZIP in `World of Warcraft\_forever_\Interface\AddOns\`. Aus dem Quellcode kannst du auch direkt den Ordner `WoWChatForever` dorthin kopieren.
3. Prüfe, dass `AddOns\WoWChatForever\WoWChatForever.toc` vorhanden ist. Starte das Spiel und melde dich an.

## Pings testen

Gib `/wcf test` ein. Nur du siehst den Beispielping oberhalb der Schlachtzugswarnungen.

Die Ping-Anzeige reagiert auf Meldungen des WoW-Ping-Systems, etwa „Angreifen“ oder „Unterstützen“. Ein einfacher Minikarten-Klick löst keine zusätzliche Meldung aus.

## Im Chat

- **Gruppe** öffnet sich beim Beitritt automatisch und heißt im Schlachtzug **Raid**. Der Tab zeigt auch den Instanzchat und Nachrichten der Gruppenleitung. Wenn du gerade tippst, wartet der Wechsel. Beim Verlassen kehrst du zum vorherigen Tab zurück, sofern du noch im Gruppen-Tab bist.
- **Gilde** zeigt den Gilden- und Offizierschat sowie den verknüpften Gilden-Discord-Chat.
- **Allgemein** behält deine normalen Gespräche, Flüsternachrichten und öffentlichen Kanäle. Hier siehst du auch die Ergebnisse von `/roll`. Ein Zähler weist auf Würfe hin, während du einen anderen Tab liest.

Beute, automatische Beutewürfe, Herstellung, Geld, Erfahrung, Ruf und gewöhnliche Systemmeldungen bleiben in diesen drei Tabs ausgeblendet. Andere Chatfenster, das Kampflog und Beute-Addons wie RollMonitor behalten ihre eigenen Meldungen.

## NPC-Dialoge ein- und ausschalten

Im Gruppen-Tab siehst du standardmäßig NPC-Gruppendialoge und Bosshinweise. In Dungeons und Raids kommen Gespräche, Rufe, Flüstern und Emotes der NPCs hinzu. Diese Zeilen erhöhen den Zähler nicht.

Mit `/wcf npc` wechselst du zu reinem Spielerchat. Wiederhole den Befehl, um die Dialoge wieder einzublenden. Die Einstellung gilt pro Charakter. Blizzards Bildschirmwarnungen bleiben in beiden Fällen aktiv.

## Hinweise

- Das Addon braucht zwei freie Chatfenster. Schließt du einen der neuen Tabs, wird er beim nächsten `/reload` wieder angelegt. Nach dem Deaktivieren des Addons kannst du übrig gebliebene Tabs per Rechtsklick schließen.
- Wenn WoW den Inhalt einer Systemmeldung vor Addons schützt, kann WoWChat Forever darin keinen manuellen Wurf erkennen.
