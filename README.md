# Call Center on Asterisk — project website

Semestral project for **VoIP I** (Faculty of Electrical Engineering and Computer Science,
VSB-TU Ostrava).

**Authors:** Sergio Alcaide Nieto and Carlos Antonio Alonso Antona

Published as: https://qkizcua2.github.io/voip-callcenter/

The website is static HTML/CSS/JS — no build step is required.

## Contents

| Path | Description |
|---|---|
| `index.html` | Single-page documentation with the seven sections required by the assignment |
| `presentation.html` | 12 slides for the 10-minute presentation (semana 14) |
| `presentation-notes.md` | Proposed speaker allocation, English script and rehearsal checklist |
| `video-intro.html` | Short architecture/tools deck: slides 1–5 before the video demo, slide 6 after |
| `video-intro-notes.md` | Timing and recording order for the short video deck |
| `css/styles.css` | Styles (sidebar navigation, code listings, responsive layout) |
| `css/presentation.css` | Dark theme for the slides |
| `js/main.js` | Scroll-spy navigation and mobile menu |
| `js/presentation.js` | Slide navigation: arrows, space, j/k, Esc (open web) |
| `lab/` | Asterisk configuration files and lab guide used by the practical demonstration |
| `images/` | Retained screenshots of the real Linphone demonstration |
| `lab/MEASUREMENTS.md` | Measurement scope, queue/CDR interpretation and test limitations |
| `validate_site.py` | Offline HTML structure, local links, IDs and image-alt checks |

## Local checks

```bash
python validate_site.py
python -m http.server 8765 --bind 127.0.0.1
```

Open http://127.0.0.1:8765/ in a browser. The structural checker uses only the
Python standard library; it is not a replacement for a full HTML validator.

## Repository state

The repository `Qkizcua2/voip-callcenter` exists (public) and already contains this initial
version. GitHub Pages has been enabled with *Deploy from a branch → `main` → `/ (root)`*,
which is why the site is published directly from the repository root.

## Publishing later changes

After the laboratory results, CDR sample and screenshots are available, add them to the
website, then publish the changes:

```bash
git add .
git commit -m "Add measured results and captures from the lab"
git push
```

GitHub Pages rebuilds automatically within a minute.

## Note about the lab files

Only the four `lab/*.conf` files belong in `/etc/asterisk/`. Keep the XML scenarios
and shell helpers together in a working lab directory; see `lab/README.md`.
The example SIP passwords are intentionally published lab credentials. Do not
reuse them on an exposed or production server. The IP-identified SIPp endpoint
is also a lab-only exception, not a public access policy.
