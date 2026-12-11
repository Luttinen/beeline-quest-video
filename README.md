# Quest Video for Beeline

Luttisen tekemä YouTube-painike WoW Foreverin tehtäväpäiväkirjaan ja tehtävänantajan ikkunaan. Painike tarjoaa kopioitavan YouTube-haun tehtävän nimellä ja numerolla. Omaan Links.lua-tiedostoon tallennettu videolinkki avaa kyseisen videon. Mukana tulee tyhjä linkkilista. Windowsissa voit myös avata YouTuben suoraan pelin päälle erilliseen paneeliin.

## Asennus

1. Asenna **Beeline – Leveling Guide** tekijältä noopz. [Beeline CurseForgessa](https://www.curseforge.com/wow/addons/beeline-leveling-guide)
2. Lataa uusimman julkaisun **Beeline_Video.zip**. Pura sen Beeline_Video-kansio pelin hakemistoon `_forever_/Interface/AddOns/`. Tai lataa Windowsin **QuestVideo-Windows.zip**, pura se omaan kansioonsa ja kaksoisnapsauta **Asenna.cmd**. Työkalu käyttää Windowsin Python-launcheria (`py -3`).
3. Käynnistä peli tai kirjoita `/reload`. Valitse quest ja paina **YouTube**. Kopioi osoite Ctrl+C:llä. Komento `/bee video 7` avaa tehtävän 7 linkin.

## Suoraan pelin päälle Windowsissa

Asenna 64-bittinen Python 3.10–3.13 ja Node.js 22.12+ sekä npm. Avaa puretusta Windows-paketista **Videopaneeli.cmd**. Ensimmäinen käynnistys lataa Python-kirjastot ja Electronin. Pidä ikkuna auki ja kirjoita pelissä kerran `/bee videopanel`. Sama komento palauttaa kopiointitilan. Vaihto+klikkaus näyttää kopioitavan linkin molemmissa tiloissa.

Paneeli tunnistaa etualalla olevan WoW Forever -ikkunan lyhyen värimerkin paikallisesti. Tunnistus käyttää ikkunan vasenta yläkulmaa ja tarvittaessa pelin asiakasalueen tilapäistä kuvakaappausta. Kuvia ei tallenneta eikä lähetetä. Kun painat painiketta, paneeli avaa YouTuben ja lähettää YouTubelle videon osoitteen tai tehtävänumeroon perustuvan haun. YouTuben tavanomainen verkkoliikenne alkaa tällöin. Sulje käynnistysikkuna lopettaaksesi paneelin.

## Päivitys ja palautus

Sulje peli, avaa **Paivita.cmd** ja käynnistä peli uudelleen. Työkalu lataa uusimman lisäosapaketin projektin GitHub Releases -sivulta ja tarkistaa SHA-256-tiivisteen. Se säilyttää oman Links.lua-tiedostosi. Edellinen lisäosakansio tallentuu pelikansion BeelineVideoBackups-hakemistoon. Palauta haluamasi kopio nimellä Beeline_Video AddOns-hakemistoon pelin ollessa suljettuna. Päivitä erillinen videopaneeli purkamalla uusin Windows-paketti uuteen kansioon.

Pelikansion voi valita ympäristömuuttujalla WOW_FOREVER_DIR. Asennus kysyy polkua, jos oletusasennusta ei löydy. Työkalu tarvitsee kirjoitusoikeuden pelikansioon.

## Tekijät

Lisäosa ja asennustyökalut: **Luttinen**. Beeline: **noopz**, erikseen asennettava riippuvuus. Pretty Wide Quest Log, Questie ja QuestieDB ovat valinnaisia. Pelihaara on WoW Forever, käyttöliittymäversio 16001. Windows-paneelin JARVIS-osien alkuperäinen tekijämerkintä on LICENSE-tiedostossa.
