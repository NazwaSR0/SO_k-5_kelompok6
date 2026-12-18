#!/bin/bash
C=api-container
sudo -v || exit 1
PID=$(docker inspect -f '{{.State.Pid}}' $C)
CG=/sys/fs/cgroup$(cut -d: -f3 /proc/$PID/cgroup)

echo "== Versi cgroup =="; stat -fc %T /sys/fs/cgroup
echo; echo "== Direktori cgroup container: $CG =="
echo -n "memory.max     : "; cat $CG/memory.max
echo -n "cpu.max        : "; cat $CG/cpu.max
echo -n "pids.max       : "; cat $CG/pids.max
echo -n "memory.current : "; cat $CG/memory.current
echo -n "memory.swap.max (bawaan): "; cat $CG/memory.swap.max

echo; echo "== Nonaktifkan swap untuk cgroup ini (setara memswap_limit = mem_limit) =="
echo 0 | sudo tee $CG/memory.swap.max >/dev/null
echo -n "memory.swap.max (sesudah): "; cat $CG/memory.swap.max

echo; echo "== Uji 1: alokasi 400 MB (> limit 256 MB) -> harus di-OOM kill (exit 137) =="
docker exec $C python -c "x=bytearray(400*1024*1024); print('seharusnya tidak sampai sini')"
echo "exit code: $?"
echo -n "memory.events  : "; tr '\n' ' ' < $CG/memory.events; echo
echo "(OOMKilled container tetap false: yang di-kill proses uji, bukan proses utama container)"

echo; echo "== Uji 2: busy loop CPU 10 detik -> CPU dibatasi ~50% =="
docker exec -d $C python -c "
import time
t=time.time()
while time.time()-t<10: pass"
sleep 3
docker stats --no-stream --format "CPU: {{.CPUPerc}}  MEM: {{.MemUsage}}" $C
echo -n "cpu.stat throttled: "; grep -E "nr_throttled|throttled_usec" $CG/cpu.stat | tr '\n' ' '; echo

echo; echo "== Uji 3: cgroup buatan sendiri (tanpa Docker) =="
sudo mkdir -p /sys/fs/cgroup/demo
echo "+memory" | sudo tee /sys/fs/cgroup/cgroup.subtree_control >/dev/null 2>&1
echo 50M | sudo tee /sys/fs/cgroup/demo/memory.max
echo 0   | sudo tee /sys/fs/cgroup/demo/memory.swap.max
echo "Masukkan shell ke cgroup 'demo' (batas 50 MB), lalu alokasi 100 MB -> akan di-kill:"
sudo bash -c 'echo $$ > /sys/fs/cgroup/demo/cgroup.procs; python3 -c "x=bytearray(100*1024*1024)"; echo "exit: $?"'
echo -n "memory.events demo: "; tr '\n' ' ' < /sys/fs/cgroup/demo/memory.events; echo
sudo rmdir /sys/fs/cgroup/demo 2>/dev/null
