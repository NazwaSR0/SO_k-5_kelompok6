#!/bin/bash
# Uji batas pids.max (jumlah proses/thread) pada api-container.
# Aman: pembatasan hanya berlaku di cgroup container, bukan di host.
C=api-container
PID=$(docker inspect -f '{{.State.Pid}}' $C)
CG=/sys/fs/cgroup$(cut -d: -f3 /proc/$PID/cgroup)

echo "== Batas proses container =="
echo -n "pids.max            : "; cat $CG/pids.max
echo -n "pids.current sebelum: "; cat $CG/pids.current
echo -n "pids.events sebelum : "; tr '\n' ' ' < $CG/pids.events; echo

echo; echo "== Uji: buat 200 proses anak di dalam container (batas 100) =="
docker exec $C python -c '
import os, time
kids = []
try:
    for i in range(200):
        pid = os.fork()
        if pid == 0:
            time.sleep(8)
            os._exit(0)
        kids.append(pid)
except OSError as e:
    print("fork GAGAL pada anak ke-%d: %s" % (len(kids) + 1, e))
print("anak yang berhasil dibuat:", len(kids))
try:
    print("pids.current saat uji:", open("/sys/fs/cgroup/pids.current").read().strip())
except OSError:
    pass
for k in kids:
    os.waitpid(k, 0)
'
echo "exit code: $?"
echo -n "pids.events sesudah : "; tr '\n' ' ' < $CG/pids.events; echo
echo -n "pids.current sesudah: "; cat $CG/pids.current
