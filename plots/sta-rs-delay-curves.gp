set terminal pngcairo size 1700,1700 enhanced font "Sans,16"
set output "sta-rs-delay-curves.png"

array names[3] = ["Plain AODV", "AODV + monitoring", "STA-RS"]
array scenarios[3] = ["stationary", "away", "toward"]
array titles[3] = ["Stationary", "Moving away", "Moving toward source"]

array bottoms[3] = [0.70, 0.42, 0.14]
array tops[3] = [0.86, 0.62, 0.34]

set style line 1 lc rgb "#0072b2" lw 2.5 pt 6 ps 0.9
set style line 2 lc rgb "#e69f00" lw 3 dt 2 pt 8 ps 1.0
set style line 3 lc rgb "#009e73" lw 2 dt 3 pt 2 ps 1.1

set border 3
set tics nomirror
set grid ytics back lc rgb "#dddddd"
set datafile missing "NaN"
set xrange [10:30]
set xtics 10,2,30
set logscale y 10
set format y "%g"
set ytics ("0.5" 0.5, "1" 1, "2" 2, "5" 5, \
           "10" 10, "100" 100, "1000" 1000)
set ylabel "End-to-end delay (ms; log scale)" offset -1,0
unset xlabel
unset key

set multiplot

set label 100 "STA-RS: delivery delay over simulation time" \
    at screen 0.55,0.975 center font ",20"
set label 101 \
    "Received packets only; each point is a mean across contributing runs" \
    at screen 0.55,0.95 center font ",14"

do for [s=1:3] {
    set lmargin at screen 0.13
    set rmargin at screen 0.97
    set bmargin at screen bottoms[s]
    set tmargin at screen tops[s]
    set title titles[s] offset 0,1 font ",18"

    set yrange [0.5:*]
    if (s==1) { set yrange [0.5:2] }

    if (s==3) {
        set xlabel "Packet send time in simulation (s)" offset 0,-0.3
        set key at screen 0.55,0.045 center horizontal \
            samplen 3 spacing 1.5 font ",14"
    }

    plot for [m=1:3] sprintf("delay-time-%s.dat",scenarios[s]) \
        using 1:(column(m+1)) with linespoints \
        ls m title names[m]

    unset label 100
    unset label 101
}

unset multiplot
unset output
