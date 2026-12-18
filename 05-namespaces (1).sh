#!/bin/bash
C=api-container
sudo -v || exit 1
PID=$(docker inspect -f '{{.State.Pid}}' $C)

echo "== PID namespace: proses terlihat dari DALAM container =="
docker exec $C sh -c 'for p in /proc/[0-9]*; do printf "PID %s : " "${p#/proc/}"; tr "\0" " " < $p/cmdline; echo; done'
echo; echo "== Dari HOST: proses utama container yang sama =="
ps -o pid,ppid,cmd -p $PID
echo "(di dalam container proses ini ber-PID 1; di host ber-PID $PID)"

echo; echo "== UTS namespace (hostname) =="
echo "container: $(docker exec $C cat /proc/sys/kernel/hostname)   |   host: $(hostname)"

echo; echo "== NET namespace (interface jaringan) =="
echo "-- container --"; docker exec $C sh -c "tail -n +3 /proc/net/dev | cut -d: -f1"
echo "-- host --"; ip -br addr | head -5

echo; echo "== MNT namespace (filesystem berbeda) =="
echo "-- container --"; docker exec $C head -2 /etc/os-release
echo "-- host --"; head -2 /etc/os-release

echo; echo "== Namespace container vs host (ID berbeda = terisolasi) =="
printf "%-8s %-26s %-26s\n" NS "container(PID $PID)" "host(PID 1)"
for ns in pid net mnt uts ipc cgroup; do
  printf "%-8s %-26s %-26s\n" $ns "$(sudo readlink /proc/$PID/ns/$ns)" "$(sudo readlink /proc/1/ns/$ns)"
done

echo; echo "== lsns (namespace milik proses container) =="
sudo lsns -p $PID
