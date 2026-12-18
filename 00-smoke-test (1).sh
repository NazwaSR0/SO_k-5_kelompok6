#!/bin/bash
# Uji CRUD API. Pakai: ./scripts/00-smoke-test.sh 8080   (Docker)  atau  8081 (VM)
P=${1:-8080}; B=http://localhost:$P
H='Content-Type: application/json'
echo "== health ==";           curl -s $B/health; echo
echo "== POST (buat) ==";      R=$(curl -s -X POST -H "$H" -d '{"title":"Halo","body":"dari Android"}' $B/api/notes); echo "$R"
ID=$(echo "$R" | grep -o '"id":[0-9]*' | cut -d: -f2)
echo "== GET (semua) ==";      curl -s $B/api/notes; echo
echo "== PUT id=$ID (ubah) =="; curl -s -X PUT -H "$H" -d '{"title":"Halo (edit)"}' $B/api/notes/$ID; echo
echo "== DELETE id=$ID ==";    curl -s -o /dev/null -w "HTTP %{http_code}\n" -X DELETE $B/api/notes/$ID
echo "== GET id=$ID (harus not found) =="; curl -s $B/api/notes/$ID; echo
