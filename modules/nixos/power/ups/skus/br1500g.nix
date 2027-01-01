{
  lib,
  description ? null,
  port ? null,
  product ? null,
  serial ? null,
  onDelay,
  offDelay,
  batteryLow,
  ...
}:

{
  driver = "usbhid-ups";
  description = if description == null then "APC Back-UPS RS 1500G" else description;
  port = if port == null then "auto" else port;
  directives = [
    "vendorid = 051D"
    "productid = 0002"
    "vendor = \"American Power Conversion\""
    "ondelay = ${toString onDelay}"
    "offdelay = ${toString offDelay}"
    "override.battery.charge.low = ${toString batteryLow}"
    "ignorelb" # Otherwise the UPS decides when its battery is low, whatever the override says.
  ]
  ++ (lib.optional (product != null) "product = \"${product}\"")
  ++ (lib.optional (serial != null) "serial = \"${serial}\"");
}
