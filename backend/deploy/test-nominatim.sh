#!/usr/bin/env bash
# Thử các dịch vụ tìm cơ sở y tế dự phòng (không phải Overpass). Chạy trên server:
#   bash ~/test-nominatim.sh
UA="SOSCare/1.0 (nearby-facilities)"
echo "== Nominatim: hospital"
curl -sS -m 20 -A "$UA" "https://nominatim.openstreetmap.org/search?q=hospital&format=jsonv2&limit=5&bounded=1&viewbox=106.695,10.771,106.755,10.711&extratags=1" | head -c 300; echo
echo "== Nominatim: clinic"
curl -sS -m 20 -A "$UA" "https://nominatim.openstreetmap.org/search?q=clinic&format=jsonv2&limit=5&bounded=1&viewbox=106.695,10.771,106.755,10.711&extratags=1" | head -c 300; echo
echo "== Photon"
curl -sS -m 20 -A "$UA" "https://photon.komoot.io/api/?q=hospital&lat=10.74198&lon=106.72495&limit=5" | head -c 300; echo
