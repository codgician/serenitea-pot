# Local names

## local-names-mdns

Every NixOS host on a local network answers to `<host>.local` and resolves such names in every program, as a Mac does. No host has to configure anything for it, whether networkd or NetworkManager manages its links. Hosts do not advertise services such as SSH or file shares.

Some links are left out:

- the ports of a virtual switch: the switch takes every packet that reaches them, so their own addresses never answer
- the sing-box tunnel, which would carry the queries into another network
- the public link of a cloud host
- wanderer, where Windows owns the network

These names work only between devices on the same link.
