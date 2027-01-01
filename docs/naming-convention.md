# Naming convention

Version: *0.1-202406*

Host names are named after terms from [Genshin Impact](https://genshin.hoyoverse.com/en/), an open-world adventure game proudly presented by HoYoverse. When naming a new host, following rules should be evaluated one by one:

- Different hosts should be named after different characters. For characters having multiple names, the name of its human appearance should be used.
- For virtual machines: Name after [*Archon*](https://genshin-impact.fandom.com/wiki/The_Seven) or [*Dragon*](https://genshin-impact.fandom.com/wiki/Dragon).
  - Resembles immortality, and being able to transform into multiple forms (like how VMs reside and could be migrated across different hosts).
- For baremetals: Name after human or other characters that has limited lifespan.
- For Non-IoT purposed hosts: If running Unix-like OS then name after female characters. Others (including subsystems like WSL) should be named after male characters.
- For IoT purpose hosts: Name after characters that are not human, archon or dragon. Examples are [*Melusine*](https://genshin-impact.fandom.com/wiki/Melusine) and [*Aranara*](https://genshin-impact.fandom.com/wiki/Aranara).
- Hosts featuring non-x86 architectures (e.g. aarch64 or risc-v family) are preferred to be named after characters from [*Fontaine*](https://genshin-impact.fandom.com/wiki/Fontaine) (or *Fontainians*) or *[Descenders](https://genshin-impact.fandom.com/wiki/Descender)*.
  - Fontaine people are unique due to originating from [*Oceanid*](https://genshin-impact.fandom.com/wiki/Oceanid).
  - Descenders are also unique due to not belonging to this world.

## Public service subdomains

Public service subdomains under `lib.codgician.zone` also prefer terms from Genshin Impact (locations, artifacts, concepts) related to the service's role, rather than the underlying software name: renaming a service later takes new certificates, DNS records and OIDC settings. Well-known protocol or functional labels (`auth`, `cache`, `git`, `matrix`, `turn`, `books`, `fin`, `amt`, `hass`, `bubbles`, `saw`, `voice`) are kept as exceptions.
