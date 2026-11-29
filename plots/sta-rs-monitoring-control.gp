set terminal pngcairo size 1800,1500 enhanced font "Sans,14"
set output "sta-rs-monitoring-control.png"

array names[3] = ["Plain AODV", "AODV + monitoring", "STA-RS"]
set style line 1 lc rgb "#0072b2" lw 2 pt 6
set style line 2 lc rgb "#e69f00" lw 2 pt 8
set style line 3 lc rgb "#009e73" lw 2 pt 7

set border 3
set tics nomirror
set grid ytics back lc rgb "#dddddd"
set bars 0.5
set key outside below center horizontal font ",12"
set lmargin 11
set rmargin 3
set tmargin 5
set bmargin 6
set xrange [-0.55:2.55]
set xtics ("Stationary" 0, "Moving away" 1, "Toward source" 2)
set xlabel "Movement scenario"

set multiplot layout 2,2 title \
    "STA-RS four-node prototype: plain and monitored AODV controls\n10 runs per configuration; points = means; whiskers = observed run ranges, not confidence intervals"

set title "Application packet delivery\nAll 10 runs included, including zero-delivery runs"
set ylabel "Packet delivery ratio (%)"
set yrange [0:110]
plot for [m=0:2] "pdr.dat" \
    using ($2==m ? $1+(m-1)*0.20 : 1/0):3:4:5 \
    with yerrorbars ls (m+1) ps 1.5 title names[m+1], \
    for [m=0:2] "pdr.dat" \
    using ($2==m ? $1+(m-1)*0.20 : 1/0):3:(sprintf("%.2f",$3)) \
    with labels offset 0,1.2 font ",10" notitle

set title "Delivered application UDP payload rate\n128 bytes per packet including SeqTsHeader; 30 s denominator"
set ylabel "Whole-run goodput (kbit/s)"
set yrange [0:1.15]
plot for [m=0:2] "goodput.dat" \
    using ($2==m ? $1+(m-1)*0.20 : 1/0):3:4:5 \
    with yerrorbars ls (m+1) ps 1.5 title names[m+1]

set title "Delay of received packets sent from 10 s onward\nMean of per-run means; labels show contributing runs"
set ylabel "Mean end-to-end delay (ms)"
set yrange [0:*]
plot for [m=0:2] "delay.dat" \
    using ($2==m ? $1+(m-1)*0.20 : 1/0):3:4:5 \
    with yerrorbars ls (m+1) ps 1.5 title names[m+1], \
    for [m=0:2] "delay.dat" \
    using ($2==m ? $1+(m-1)*0.20 : 1/0):5:(sprintf("%d/10",$6)) \
    with labels offset 0,1 font ",10" notitle

set title "Custom monitoring payload accepted by sockets\n1 kB = 1000 bytes; excludes headers, AODV, ARP, ACKs and retries"
set ylabel "Monitoring UDP payload (kB/run)"
set yrange [0:36]
plot for [m=0:2] "monitoring.dat" \
    using ($2==m ? $1+(m-1)*0.20 : 1/0):3:4:5 \
    with yerrorbars ls (m+1) ps 1.5 title names[m+1]

unset multiplot
unset output

set terminal pngcairo size 1600,1700 enhanced font "Sans,14"
set output "sta-rs-monitoring-control-goodput.png"
set multiplot layout 3,1 title \
    "Application goodput versus simulation time\nMean across all 10 runs; one-second reception bins; identical curves may overlap"

set xrange [0:30]
set xtics 0,5,30
set yrange [0:*]
set xlabel "Simulation time (s)"
set ylabel "Application goodput (kbit/s)"
set arrow 1 from 10,graph 0 to 10,graph 1 \
    nohead dt 2 lc rgb "#777777"

array scenarios[3] = ["stationary", "away", "toward"]
array titles[3] = [ \
    "Stationary: dashed line marks the matched 10 s analysis boundary", \
    "Moving away: relay movement starts at 10 s", \
    "Moving toward source: relay movement starts at 10 s"]

do for [s=1:3] {
    set title titles[s]
    plot for [m=1:3] sprintf("goodput-%s.dat",scenarios[s]) \
        using (($1+$2)/2):(column(m+2)) \
        with linespoints ls m dt m ps 0.7 title names[m]
}

unset multiplot
unset output
