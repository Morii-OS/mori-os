#!/usr/bin/env bash
# What did the validation harness change on this installed disk?
# Needed so an installation report can separate the installer's output from the harness's edits.
set -u
echo "== harness footprint, $(date -u '+%Y-%m-%d %H:%M:%S UTC')"

echo "--- /etc/mori-validation-harness.note"
if [[ -e /etc/mori-validation-harness.note ]]; then
  stat -c '%n mode=%a size=%s mtime=%y' /etc/mori-validation-harness.note
  sed 's/^/   | /' /etc/mori-validation-harness.note
else
  echo "absent - the harness never marked this disk, so any edit below is unexplained"
fi

echo "--- kernel command lines the installed system actually carries"
for f in /boot/grub/grub.cfg /boot/efi/EFI/debian/grub.cfg /boot/efi/EFI/BOOT/grub.cfg /etc/default/grub; do
  if [[ -e $f ]]; then
    printf '%s: mode=%s size=%s mtime=%s  console= on %s line(s)\n' "$f" \
      "$(stat -c %a "$f")" "$(stat -c %s "$f")" "$(stat -c %y "$f")" \
      "$(grep -c 'console=' "$f"; true)"
    grep -o 'console=[a-zA-Z0-9,]*' "$f" 2>/dev/null | sort | uniq -c | sed 's/^/   /'
    grep -n 'mori-harness\|validation harness\|inspect-installed' "$f" 2>/dev/null | sed 's/^/   marker: /'
  else
    echo "$f: absent"
  fi
done

echo "--- serial getty, and whether it is the kernel console that starts it"
echo "serial-getty@ttyS0: $(systemctl is-enabled serial-getty@ttyS0.service 2>&1) / $(systemctl is-active serial-getty@ttyS0.service 2>&1)"
echo "kernel boot args in use: $(tr -d '\0' < /proc/cmdline)"
echo "/etc/issue: $(head -2 /etc/issue 2>/dev/null | tr '\n' '|')"
echo "/etc/issue.net: $(head -1 /etc/issue.net 2>/dev/null)"

echo "--- what the installer left configured for autologin"
for f in /etc/cutefish-dm.conf /etc/sddm.conf.d; do
  if [[ -e $f ]]; then echo "$f: present"; sed 's/^/   | /' "$f" 2>/dev/null | head -20; else echo "$f: absent"; fi
done
ls /etc/cutefish-dm.conf.mori-harness-backup 2>/dev/null && echo "   (backup of the product file exists)" || echo "   no cutefish-dm backup file"

echo "--- sleep targets. systemctl on this build has no is-masked verb (it answers"
echo "    \"Unknown command verb 'is-masked'\"), so is-enabled is used, which reports masked too."
for t in sleep.target suspend.target hibernate.target hybrid-sleep.target; do
  echo "   $t: is-enabled=$(systemctl is-enabled "$t" 2>&1)"
done

echo "MORI_HARNESS_FOOTPRINT_DONE"
