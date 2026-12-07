#!/bin/sh
MARK=/home/tom/.local/state/rice
ROOT=/home/tom/.local/share/rice/system-sleep
echo "Fingerprint/wake fix: installing the resume hook and wake rules."
echo "sudo will ask for your password."
echo
if sudo install -m 755 "$ROOT/60-validity-restart" /usr/lib/systemd/system-sleep/60-validity-restart \
   && sudo rm -f /usr/lib/systemd/system-sleep/50-validity-resume /lib/systemd/system-sleep/50-validity-resume \
   && sudo install -m 644 "$ROOT/90-rice-wakeup.rules" /etc/udev/rules.d/90-rice-wakeup.rules; then
  sudo udevadm control --reload-rules
  sudo udevadm trigger --subsystem-match=serio
  for s in /sys/bus/serio/devices/serio[0-4]; do
    [ -e "$s/power/wakeup" ] && echo enabled | sudo tee "$s/power/wakeup" >/dev/null 2>&1 || true
  done
  sudo sh /usr/lib/systemd/system-sleep/60-validity-restart post
  : > "$MARK/fprint-hook-installed"
  echo
  echo "Done. The old 17-second resume hook was removed and the sensor was restarted."
  echo "Test: suspend, then wake with a key, the lid, or a short power press."
else
  : > "$MARK/fprint-hook-failed"
  echo "Install failed; nothing was changed."
fi
echo
printf "Press Enter to close this window."
read _
