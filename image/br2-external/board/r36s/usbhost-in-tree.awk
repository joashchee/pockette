# usbhost-in-tree.awk: turns a decompiled R36S tree (dtc -O dts) into the test tree whose USB-C controller (usb@ff300000, dwc2) is a host only,
# as the unit's stock tree runs the port without OTG detection. In mainline's phy-rockchip-inno-usb2.c (6.12) a host-only controller makes the
# PHY's OTG port skip its charger detection and OTG state machine (no bvalid or ID interrupts), while it still powers the port; on the Wi-Fi unit
# a USB-C device came up only sometimes once the radio had left the bus (docs/USB-PORT-CHECK.md). For a test card only: copy the result over
# the tree on BOOT. Prints "usbhost-in-tree: done" on stderr only when it changed the node.
/^[ \t]*usb@ff300000 \{/ { inn = 1; depth = 0 }
inn {
  if ($0 ~ /\{[ \t]*$/) depth++
  if ($0 ~ /^[ \t]*\};/) { depth--; if (depth == 0) { inn = 0; if (changed) print "usbhost-in-tree: done" > "/dev/stderr" } }
  if (depth == 1 && $0 ~ /^[ \t]*dr_mode = "otg";/) { sub(/"otg"/, "\"host\""); changed = 1 }
}
{ print }
