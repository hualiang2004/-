#!/usr/bin/env bash
# 把三段 CC0 录音剪成首尾接得上的循环：雨声、雨打铁皮、炉火。来源见 assets/sounds/SOURCES.md。
# tools/cut_loops.sh 雨.ogg 排水沟.mp3 壁炉.wav
set -euo pipefail
out="$(dirname "$0")/../assets/sounds"
# 源文件 从第几秒 多长 滤波 名字 响度。最后两秒和开头前的两秒叠着淡变，成品比多长少两秒。
cut() {
	ffmpeg -v error -y -ss "$2" -t $(($3 + 2)) -i "$1" -filter_complex "[0:a]aformat=channel_layouts=mono,aresample=32000,$4,asplit[a][b];[a]atrim=2:$(($3 + 2)),asetpts=PTS-STARTPTS,asplit[m][n];[b]atrim=0:2,asetpts=PTS-STARTPTS[head];[m]atrim=0:$(($3 - 2)),asetpts=PTS-STARTPTS[body];[n]atrim=$(($3 - 2)):$3,asetpts=PTS-STARTPTS[tail];[tail][head]acrossfade=d=1.99:c1=qsin:c2=qsin[seam];[body][seam]concat=n=2:v=0:a=1,loudnorm=I=$6:TP=-2,aresample=32000[o]" -map "[o]" -c:a libvorbis -q:a 1 "$out/$5.ogg"
}
cut "$1" 1 20 "highpass=f=90" rain -20
cut "$2" 8 20 "highpass=f=180,equalizer=f=420:t=q:w=1.2:g=6,equalizer=f=1500:t=q:w=1.5:g=3,lowpass=f=4200" roof -20
cut "$3" 2 16 "highpass=f=120" fire -22
