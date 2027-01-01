#!/bin/bash
# Checks the status bar blocks with stub programs: sh tests/test_scripts.sh
cd "$(dirname "$0")/.." || exit 1
bar=$PWD/usr/share/phyos/statusbar util=$PWD/usr/share/phyos/util-scripts
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fail=0
check() { [ "$2" = "$3" ] && echo "ok   $1" || { echo "FAIL $1: '$2', wanted '$3'"; fail=1; }; }
for f in "$bar"/* "$util"/*; do
	case $(head -n 1 "$f") in "#!"*sh) ;; *) continue ;; esac
	case $f in */bm) zsh -n "$f" ;; *) bash -n "$f" ;; esac || { echo "FAIL syntax: $f"; fail=1; }
done

mkdir -p "$t/bin" "$t/data" "$t/bat/BAT0"
export PATH=$t/bin:$PATH XDG_DATA_HOME=$t/data HOME=$t
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$t/bin/$1"; chmod +x "$t/bin/$1"; }
stub dunstify 'echo "$*" >> "'"$t"'/notes"'
stub systemctl :
stub pkill :
stub ping :

# a battery that runs down warns once at each of 20, 10 and 5 percent
sed "s#/tmp/#$t/#g; s#/sys/class/power_supply#$t/bat#" "$bar/pOS-battery" > "$t/battery"
echo Discharging > "$t/bat/BAT0/status"
for c in 25 19 15 9 8 4 3; do echo $c > "$t/bat/BAT0/capacity"; sh "$t/battery" > /dev/null; done
check "battery warnings" "$(grep -o '<[0-9]*%' "$t/notes" | paste -sd' ')" "<20% <10% <5%"

# the weather download fails: the last report stays
echo old > "$t/data/weatherreport"; touch -d yesterday "$t/data/weatherreport"
stub curl 'exit 22'
sh "$bar/pOS-weather" > /dev/null
check "weather report kept" "$(cat "$t/data/weatherreport")" old

# the price download must not hold the bar's pipe open
mkdir -p "$t/data/crypto-prices"; touch -d yesterday "$t/data/crypto-prices"
stub curl 'sleep 3; echo 1'
s=$(date +%s); out=$(sh "$bar/pOS-crypto"); e=$(date +%s)
[ $((e - s)) -lt 2 ]; check "crypto returns at once" $? 0

# pOS-pin replaces only the lines of the program itself
mkdir -p "$t/h"
printf 'Steam steam 0\nSt st 0\n' > "$t/.phypin"
stub xprop "echo 'WM_CLASS(STRING) = \"st\", \"St\"'"
stub pOS-powermenu :
stub tput :
yes '' | bash "$util/pOS-pin" > /dev/null 2>&1
check "pOS-pin" "$(cut -d' ' -f1 "$t/.phypin" | paste -sd' ')" "Steam St"
exit $fail
