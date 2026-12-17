#!/usr/bin/env bash
# Thử các máy chủ Overpass bằng đúng truy vấn của app (quanh Quận 7). Chạy trên server:
#   bash ~/test-overpass.sh
Q='data=[out:json][timeout:15];(nwr["amenity"~"^(hospital|clinic)$"](around:3000,10.74198,106.72495););out center tags 5;'
for u in \
  https://overpass-api.de/api/interpreter \
  https://overpass.openstreetmap.fr/api/interpreter \
  https://maps.mail.ru/osm/tools/overpass/api/interpreter \
  https://overpass.private.coffee/api/interpreter \
  https://overpass.kumi.systems/api/interpreter; do
  echo "== $u"
  curl -sS -m 25 -A "SOSCare/1.0 (nearby-facilities)" -X POST "$u" --data-urlencode "$Q" | head -c 70 | tr '\n' ' '
  echo
done
