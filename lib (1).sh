# fungsi bantu: tunggu endpoint health -> kembalikan waktu (ms)
now_ms() { date +%s%N | cut -b1-13; }
wait_health() {   # $1 = url
  until [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 1 "$1")" = "200" ]; do sleep 0.1; done
}
