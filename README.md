# Adaptive Routing in MANETs

## STA-RS — Signal-Trend-Aware Relay Selection

**COMP 5213 — Computer Networks | Lakehead University | Group 8**

STA-RS is a custom relay-selection prototype implemented in **ns-3.46**. It combines received signal quality, recent signal weakening, onward-link verification, and failure feedback to choose a relay and control application forwarding.

**Current status:** implementation and repeated evaluation are complete for the tested four-node topology. The project has progressed beyond observing links: STA-RS now changes the source's forwarding next hop, and packet traces verify the selected path. Literature discussion and the explanation of plain-AODV zero-delivery runs still need final review.

In the latest comparison, STA-RS delivered **900/900 application packets across 30 runs**. In the moving-away scenario, it delivered **300/300**, compared with **293/300 for AODV with monitoring**. These results describe the tested prototype, not a general guarantee for MANETs.

This README is the project walkthrough and presentation reference. The [project log](docs/project-log.md) preserves the chronological experiments, debugging, and earlier results.

## Contents

- [1. Overview and research question](#1-overview-and-research-question)
- [2. Research foundation](#2-research-foundation)
- [3. Development walkthrough](#3-development-walkthrough)
- [4. How STA-RS works](#4-how-sta-rs-works)
- [5. Experimental setup and comparisons](#5-experimental-setup-and-comparisons)
- [6. Measurement definitions and units](#6-measurement-definitions-and-units)
- [7. Results](#7-results)
- [8. Conclusions and limitations](#8-conclusions-and-limitations)
- [9. Reproduce the evaluation](#9-reproduce-the-evaluation)
- [10. Repository guide](#10-repository-guide)
- [11. Submission status](#11-submission-status)
- [12. References](#12-references)

## 1. Overview and research question

A **Mobile Ad Hoc Network (MANET)** consists of wireless devices that can move and forward packets for one another without a fixed access point. Movement can weaken a link or break an existing path.

| Term | Meaning in this project |
|---|---|
| Source | Node generating application packets |
| Destination | Node receiving the application packets |
| Relay | Intermediate node forwarding packets |
| Hop | One transmission between neighbouring devices |
| AODV | Ad hoc On-Demand Distance Vector; the standard routing baseline |
| Received signal power | Strength of a successfully received radio frame, measured in dBm |
| Onward link | Connection from a candidate relay to the destination |
| Ablation | Experiment disabling one component to examine its contribution |

**Research question:** can a relay selector use signal trends and evidence of onward connectivity to maintain delivery and reduce observed delay when nodes move, and what monitoring cost does this introduce?

Three practical problems guide the design:

1. A relay's signal can weaken before application delivery stops.
2. A relay can remain close to the source while losing its onward connection.
3. A freshness timeout can react too slowly after a transmission failure.

AODV provides the standard baseline. STA-RS adds a custom selection and feedback mechanism; the project evaluates its behaviour rather than merely running two existing routing protocols.

## 2. Research foundation

The proposal identifies three papers published in 2023–2024. They provide research context for mobility, connectivity maintenance, and stable-link selection. The table distinguishes their methods from this project's implementation.

| Foundation | Published approach | Connection to STA-RS and implementation boundary |
|---|---|---|
| [1] ARMR, 2024 | Link-lifetime estimation and adaptive Q-learning for mobility-aware routing in heterogeneous wireless body area networks | Motivates attention to changing links. STA-RS uses a deterministic signal-trend score; it does not implement Q-learning or the paper's link-lifetime estimator. |
| [2] Optimized clustering, 2024 | Improved rabbit optimization for cluster-head selection and cluster maintenance under mobility | Provides context for maintaining connectivity as topology changes. STA-RS checks two candidate relays; it does not implement clustering or rabbit optimization. |
| [3] ACEAMR, 2023 | Multipath routing combining stable-link prediction, congestion feedback, and energy-aware selection | Motivates considering stability alongside current link quality. STA-RS uses signal trends and delivery evidence; it does not implement the paper's congestion, energy, or multipath algorithms. |

This mapping is a **conceptual relationship**, not a claim that STA-RS reproduces or outperforms these papers. The numerical scoring constants below are project choices, not claimed to be taken from those publications. The literature summary is supported by publisher/author records and available article text; a complete equation-level comparison remains to be checked against all three full papers.

The current contribution is the implementation and controlled evaluation of a source-side selector combining signal trends, fresh onward evidence, and event-driven failure feedback. Its global novelty has not been established.

## 3. Development walkthrough

Earlier experiments explain why each component was added. Their results belong to their own configurations and should not be combined as one final dataset.

| Step | What we did | What we learned and changed |
|---|---|---|
| 1. Establish AODV baselines | Tested stationary and moving relays | The three-node demonstration delivered 30/30 with a stationary relay and 10/30 after its only relay moved away. An alternate-relay demonstration recovered delivery with 29/30. |
| 2. Observe gradual movement | Recorded received signal power and node positions | Signal weakening was observable before reception stopped, motivating trend-based scoring. |
| 3. Define and verify scores | Implemented Python replay and live C++ scoring | Live and replay results agreed within tolerance across 120 early candidate rows and 180 probe-based rows. These checks validate those scoring versions, not every later feedback state. |
| 4. Validate candidate paths | Tested each relay alone and a no-relay control | Either relay independently supported a two-hop path; the no-relay control delivered 0/30. |
| 5. Connect selection to forwarding | Installed selected source routes and traced forwarded packets | Candidate preferences became actual next-hop changes. The controlled moving prototype delivered 30/30 versus AODV's 29/30 in that initial run. |
| 6. Add regular probes | Identified periodic neighbour probes for both relays | Reduced dependence on uneven application/routing traffic for signal samples. Fixed and adaptive scoring switched at 12 s; strongest-signal selection switched at 14 s in the probe comparison. All delivered 30/30. |
| 7. Verify the onward link | Required fresh destination evidence reported through the relay | In the toward-source ablation, delivery increased from 13/30 without the check to 28/30 with it. A strong source-side signal alone was insufficient. |
| 8. Validate unicast delivery | Added staggered relay-to-destination unicast tests and broadcast return feedback | Onward evidence now reflects received unicast test packets. Earlier feedback and startup issues are recorded in the project log. |
| 9. Add failure feedback | Reported final relay-to-destination MAC transmission failures to the source | The selector could reconsider a relay before waiting for evidence to expire. Repeated toward-source delivery increased from 280/300 to 300/300. |
| 10. Evaluate controls and trade-offs | Ran the 150-run component comparison and the 90-run monitoring-control comparison | Measured delivery, goodput, received-packet delay, and custom monitoring payload. Plain and monitored AODV expose the effect of monitoring itself. |

## 4. How STA-RS works

### 4.1 Candidate paths and forwarding architecture

```mermaid
flowchart TD
    S["Node 0: source"] --> R1["Node 1: relay 1"]
    S --> R2["Node 2: relay 2"]
    R1 --> D["Node 3: destination"]
    R2 --> D
```

The diagram shows candidate paths, not a guarantee that every link remains usable.

The prototype uses configured relay-to-destination host routes. At the source, a higher-priority static host route directs application traffic through the selected relay. AODV remains available as fallback when the selector removes its source-route override.

This is a **controlled forwarding prototype**, not a complete distributed MANET routing protocol. Configured onward routes differ structurally from AODV's route discovery. The custom eligibility checks apply to selector decisions; they do not impose the same checks on an AODV fallback route.

### 4.2 Collect measurements

- Each relay sends a 64-byte neighbour probe every **0.5 s**. The source identifies these probes in successfully received Wi-Fi frames and records signal power.
- Each relay also sends a 64-byte **unicast validation packet** toward the destination every **0.5 s**.
- The destination confirms received validation packets, and the relay reports this evidence back to the source using broadcast feedback.
- The source uses the original validation timestamp to determine evidence age.

Signal samples describe received frames, not continuously available measurements. Unreceived frames provide no signal-power sample. Source-side reception also does not by itself prove the reverse-direction link works; the radio model and directional assumptions matter.

### 4.3 Check eligibility and calculate scores

The score uses a **3 s observation window**, at least **three samples spanning 1 s**, and a latest-sample age of at most **2 s**. With onward verification enabled, the candidate also requires destination evidence no older than **2 s**, and no unresolved failure report.

For candidate relay `i`, `clip(x, 0, 1)` limits a value to the interval from zero to one:

```text
Q_i = clip((latest_signal_dbm + 85) / 35, 0, 1)
D_i = max(0, -linear_fit_slope_db_per_second)
S_i = 1 - clip(D_i / 5, 0, 1)

w_stability = 0.2 + 0.6 * clip(max(D_i among eligible candidates) / 5, 0, 1)
w_quality   = 1 - w_stability

adaptive_score_i = w_quality * Q_i + w_stability * S_i
fixed_score_i    = 0.5 * Q_i + 0.5 * S_i
```

`Q_i` and `S_i` are dimensionless. `D_i` is signal weakening in **dB/s**, estimated by a straight-line fit. The adaptive stability weight ranges from **0.2 to 0.8** and is shared by eligible candidates at a decision time.

The strongest-signal comparison uses the latest eligible signal measurement. Exact score ties prefer the lower relay ID. The normalization bounds of **−85 to −50 dBm** and weakening scale of **5 dB/s** are provisional design settings, not validated reception thresholds. The score measures recent weakening; it does not directly measure speed or predict remaining link lifetime.

### 4.4 Respond to failures and recovery

Periodic candidate evaluation occurs once per second. With failure feedback enabled, a relay reports a final MAC data-transmission failure to the destination, subject to a **0.5 s minimum report interval**. The source re-evaluates candidates when it receives a relevant failure report.

A reported failure blocks that relay until newer successful validation evidence is available. Failure information reaches the source through packets; it is not supplied through direct access to another node's internal failure state. Feedback can itself be lost, and stale positive evidence can persist until its timeout.

```mermaid
flowchart TD
    O["Probe observations and received feedback"] --> E{"Fresh samples and onward evidence; no unresolved failure?"}
    E -->|Yes| S["Calculate eligible relay scores"]
    E -->|No| X["Exclude candidate"]
    S --> C{"Any eligible relay?"}
    X --> C
    C -->|Yes| R["Select relay and update source host route"]
    C -->|No| A["Remove source override; allow AODV fallback"]
```

### 4.5 Verify actual forwarding

The simulations log `SIGNAL_RX`, candidate scores, `ROUTE_SELECTION`, onward evidence, failure reports, `UDP_FORWARD`, and `UDP_RX`. Relay forwarding traces identify which node forwarded an application packet. An AODV table snapshot alone does not describe the active static override used by STA-RS.

## 5. Experimental setup and comparisons

### Shared setup for the repeated evaluations

| Parameter | Setting |
|---|---|
| Simulator and implementation | ns-3.46; C++ simulations and Python analysis |
| Topology | Four nodes; two candidate relays; one application flow |
| Initial positions | Source `(0,0)` m; relay 1 `(35,10)` m; relay 2 `(35,-25)` m; destination `(70,0)` m |
| Radio | Wi-Fi 802.11a, ad hoc MAC, constant 6 Mbit/s data/control modes |
| Propagation | Log-distance loss and constant-speed propagation delay |
| Mobility | Constant-velocity model; relay 1 moves in movement scenarios |
| Scenarios | Stationary; positive-y movement away; negative-x movement toward source |
| Movement | Starts at 10 s; speed 5 m/s; toward-source movement stops after 6 s; away movement continues to simulation end |
| Duration | 30 s |
| Application | UDP, 30 packets, 128-byte payload including SeqTsHeader |
| Send schedule | First packet at 0.5 s; interval 1 s |
| Randomness | Seed 12345; run numbers 1–10 per configuration/scenario |
| Neighbour probes | 64-byte payload; interval 0.5 s; starts 0.25 s and 0.375 s for relays 1 and 2 |
| Unicast validation | 64-byte payload; interval 0.5 s; starts 0.30 s and 0.425 s |
| Monitoring TTL | One hop |
| Onward evidence age limit | 2 s |

Exact commands and the source snapshot accompany the repeated trial directories. Matching run numbers do not imply identical event sequences after methods generate different traffic or take different forwarding decisions.

### Evaluation A: component comparisons — 150 simulations

Three scenarios × five configurations × ten runs:

1. AODV with monitoring and failure reporting.
2. Strongest-signal selector with failure feedback.
3. Fixed-weight selector with failure feedback.
4. STA-RS without failure feedback.
5. STA-RS with failure feedback.

Custom selectors share the configured onward-route architecture. This comparison tests the complete mechanisms and the failure-feedback component; it does not establish a unique adaptive-weight benefit.

### Evaluation B: monitoring controls — 90 simulations

| Configuration | Custom monitoring | Custom selection | Configured onward routes | Failure reports |
|---|---|---|---|---|
| Plain AODV | Disabled | Disabled | No | Disabled |
| AODV + monitoring | Enabled | Disabled | No | Enabled |
| STA-RS | Enabled | Adaptive | Yes | Enabled |

The plain baseline retains standard AODV behaviour. The monitored baseline uses AODV with additional traffic so the effect of adding monitoring can be examined separately from the complete STA-RS system. Neither comparison isolates adaptive weights alone.

## 6. Measurement definitions and units

| Metric | Definition | Unit and interpretation |
|---|---|---|
| Packet delivery ratio (PDR) | Received unique application packets / sent packets × 100 | **%**; includes zero-delivery runs |
| Whole-run application goodput | Received UDP payload bytes × 8 / 30 s / 1000 | **kbit/s**; decimal units; includes SeqTsHeader |
| Goodput versus time | Received UDP payload bits in each one-second reception bin / 1000 | **kbit/s**, plotted against simulation time **(s)** |
| End-to-end delay | Application reception time minus application send time | **ms**; received packets only |
| Post-10 s mean delay | Per-run mean delay for received packets sent at or after 10 s, then mean across valid runs | **ms**; contributing-run counts reported |
| Custom monitoring payload | Socket-accepted probe, validation, confirmation, onward-report, and failure-report messages × 64 bytes | **kB/run**; 1 kB = 1000 bytes |
| Observed delivery gap | Difference between consecutive recorded arrival times | **s**; not exact route-repair duration |

The application offers a nominal **1.024 kbit/s** payload rate. This low-load experiment does not measure network capacity. Buffered packets can make a reception bin temporarily exceed the nominal offered rate.

Lost packets have no delay measurement and are never assigned zero delay. Zero-reception runs remain in PDR and goodput but have undefined delay. Stationary runs use 10 s as a matched analysis boundary, not a movement event.

Monitoring payload excludes AODV, ARP, IP/UDP/MAC headers, acknowledgements, and retries. Socket acceptance does not prove transmission or delivery. **Zero custom monitoring payload does not mean zero network overhead.**

All 90 evaluation-B summaries were checked against unique reception records and send-time/delay consistency. Plain-AODV logs were also checked for zero custom monitoring attempts and accepted messages. Summary whiskers show observed run minimum–maximum, **not confidence intervals**.

## 7. Results

### 7.1 Latest comparison: plain AODV, monitored AODV, and STA-RS

Dataset: [`results/relay-monitoring-control/repeated-9arhKr/`](results/relay-monitoring-control/repeated-9arhKr/).

Each row summarizes ten runs and 300 transmitted application packets. Delay values average per-run means for received packets sent from 10 s onward.

| Scenario | Method | Delivery (%) | Goodput (kbit/s) | Mean delay (ms) | Delay runs | Monitoring (kB/run) |
|---|---|---:|---:|---:|---:|---:|
| Stationary | Plain AODV | 80.00 | 0.8192 | 0.6883 | 8/10 | 0.00 |
| Stationary | AODV + monitoring | 100.00 | 1.0240 | 0.6883 | 10/10 | 30.71 |
| Stationary | STA-RS | 100.00 | 1.0240 | 0.6882 | 10/10 | 30.72 |
| Moving away | Plain AODV | 78.67 | 0.8055 | 1.0489 | 8/10 | 0.00 |
| Moving away | AODV + monitoring | 97.67 | 1.0001 | 1.0221 | 10/10 | 27.06 |
| Moving away | STA-RS | 100.00 | 1.0240 | 0.7303 | 10/10 | 28.23 |
| Toward source | Plain AODV | 78.67 | 0.8055 | 7.6726 | 8/10 | 0.00 |
| Toward source | AODV + monitoring | 100.00 | 1.0240 | 0.8981 | 10/10 | 26.42 |
| Toward source | STA-RS | 100.00 | 1.0240 | 0.7301 | 10/10 | 27.81 |

**Plain-AODV failures:** runs 8 and 9 received no application packets in every scenario, including stationary. These observations are retained. Their cause still needs verification in this batch; resemblance to earlier startup failures is not proof of the same cause. The larger difference against plain AODV includes these failures and the effects of monitoring, so it cannot be attributed solely to adaptive scoring.

![Delivery, goodput, delay, and monitoring comparison](results/relay-monitoring-control/repeated-9arhKr/comparison/sta-rs-monitoring-control.png)

*Points are means; whiskers show observed run ranges. Delivery and goodput include all ten runs. Plain-AODV delay uses eight valid runs; the other configurations use ten.*

![Application goodput versus simulation time](results/relay-monitoring-control/repeated-9arhKr/comparison/sta-rs-monitoring-control-goodput.png)

*Goodput uses one-second reception bins and all ten runs. The dashed boundary is 10 s. Matching curves overlap. A lower average does not mean every individual run continuously delivered at that lower rate.*

![End-to-end delay versus packet send time](results/relay-monitoring-control/repeated-9arhKr/comparison/sta-rs-delay-curves.png)

*Mean delay of received copies of each packet, plotted by send time. Contributing-run counts are saved in `delay-time-*.dat`; losses have no delay value. The vertical axis is logarithmic and its range differs between panels. Lines connect sampled means. STA-RS has small delay spikes of its own; read this figure alongside delivery results.*

### 7.2 Benefit versus monitoring cost

The monitored-AODV comparison helps separate the effects of custom selection from simply adding monitoring traffic, although configured onward routes remain a difference.

| Scenario | Observed STA-RS outcome relative to monitored AODV |
|---|---|
| Stationary | Both delivered 300/300; mean delay was essentially the same. |
| Moving away | 300/300 versus 293/300 delivered: **+2.33 percentage points PDR**. Mean received-packet delay after 10 s was approximately **28.5% lower**, with approximately **4.3% more custom monitoring payload**. |
| Toward source | Both delivered 300/300. Mean received-packet delay after 10 s was approximately **18.7% lower**, with approximately **5.3% more custom monitoring payload**. |

These are descriptive differences in the measured means. Delay ranges overlap, and statistical significance has not been established. Each run sends only 3.84 kB of application payload, while STA-RS generates roughly 28–31 kB of socket-accepted monitoring payload; low overhead is therefore not an established benefit.

### 7.3 What failure feedback contributes

Dataset: [`results/relay-failure-feedback/repeated-wuKU9x/`](results/relay-failure-feedback/repeated-wuKU9x/).

| Configuration | Stationary PDR (%) | Moving away PDR (%) | Toward-source PDR (%) |
|---|---:|---:|---:|
| AODV + monitoring and failure reporting | 100.00 | 97.67 | 100.00 |
| Strongest signal + failure feedback | 100.00 | 100.00 | 100.00 |
| Fixed weights + failure feedback | 100.00 | 100.00 | 100.00 |
| STA-RS without failure feedback | 100.00 | 100.00 | 93.33 |
| STA-RS with failure feedback | 100.00 | 100.00 | 100.00 |

Each cell covers ten runs and 300 sent application packets. In the toward-source scenario, enabling failure feedback increased STA-RS delivery from **280/300 to 300/300**, a **6.67 percentage-point improvement**. Strongest-signal and fixed-weight selectors with feedback also delivered all packets; this evaluation does not establish an additional delivery advantage from adaptive weights.

![Failure-feedback contribution and comparison methods](results/relay-failure-feedback/repeated-wuKU9x/comparison/sta-rs-failure-feedback-pdr.png)

The 150-run and 90-run batches have different experimental purposes and overlapping configurations. They are not pooled as independent evidence to inflate the sample size.

## 8. Conclusions and limitations

### Conclusions supported by the experiments

1. **STA-RS is implemented and controls forwarding.** Packet traces confirm that source selections affect the relay carrying application traffic.
2. **Signal trends can support earlier selection.** In the controlled probe comparison, fixed and adaptive scoring changed preference before strongest-signal selection. Earlier selection alone does not prove better delivery.
3. **Onward verification and failure feedback address observed weaknesses.** Component experiments show the importance of checking more than the source-side signal and responding before a freshness timeout expires.
4. **The complete prototype maintained delivery in the tested repeated scenarios**, with lower measured mean delay than monitored AODV in the movement scenarios, at added monitoring cost.

### Limits of the evidence

- Four nodes, one low-rate application flow, prescribed movement, and ten run numbers per configuration do not establish performance at larger scale or under congestion.
- Configured onward routes are part of the prototype. General distributed route discovery and multi-hop STA-RS integration are not implemented.
- Adaptive weights have not demonstrated better delivery than the fixed-weight or strongest-signal selectors with failure feedback in the repeated tests.
- The two plain-AODV zero-delivery runs per scenario need a verified explanation before stronger baseline claims are made.
- Signal normalization, observation windows, freshness limits, and failure-report intervals require sensitivity evaluation. Received-only signal samples can hide losses.
- Timestamp handling uses simulator time; clock synchronization and realistic feedback loss deserve further evaluation.
- Monitoring payload is measured, but total network overhead, energy consumption, and computational cost are not established.
- No head-to-head reproduction of the three foundation papers or claim of global novelty is made.

**Project conclusion:** STA-RS demonstrates a working signal-trend-aware relay-selection mechanism with onward verification and failure feedback. Its benefits are scenario-specific and must be presented together with the monitoring cost, routing assumptions, and comparison controls.

## 9. Reproduce the evaluation

### 9.1 Build the current simulation

The development setup keeps the project and ns-3 in sibling directories. CMake is used directly because the ns-3 launcher encountered a Python 3.14 argument-parsing issue in that environment.

```bash
project_dir="$HOME/Projects/Adaptive-Routing-in-MANETs"
ns3_dir="$HOME/Projects/ns-3.46"

ln -sfn "$project_dir/simulations/relay-monitoring-control.cc" \
  "$ns3_dir/scratch/relay-monitoring-control.cc"

cmake -S "$ns3_dir" -B "$ns3_dir/cmake-cache" &&
cmake --build "$ns3_dir/cmake-cache" \
  --target scratch_relay-monitoring-control --parallel 2
```

### 9.2 Run a new 90-simulation batch

```bash
cd ~/Projects/Adaptive-Routing-in-MANETs
bash scripts/run-monitoring-control-evaluation.sh
```

The runner creates a new trial directory and records its location. It preserves run commands, a manifest, source snapshot, and build/source hashes. Use the **new printed directory** when analysing a new batch; do not overwrite preserved trials.

### 9.3 Re-analyse the preserved batch

```bash
cd ~/Projects/Adaptive-Routing-in-MANETs
python3 scripts/extract-monitoring-control-metrics.py \
  results/relay-monitoring-control/repeated-9arhKr
```

The extractor writes per-run metrics, summary metrics, per-second goodput records, and measurement definitions under `metrics/`. It checks application reception counts and plain-AODV monitoring counters.

### 9.4 Regenerate the preserved figures

```bash
project_dir="$HOME/Projects/Adaptive-Routing-in-MANETs"
plot_dir="$project_dir/results/relay-monitoring-control/repeated-9arhKr/comparison"

(
  cd "$plot_dir" &&
  gnuplot "$project_dir/plots/sta-rs-monitoring-control.gp" &&
  gnuplot "$project_dir/plots/sta-rs-delay-curves.gp"
)
```

These commands use the preserved `.dat` plot inputs. The one-off conversion from metric CSVs/raw logs to those inputs should be consolidated into a committed preparation script before claiming a fully automated fresh-run-to-figure workflow.

The 150-run evaluation uses `simulations/relay-failure-feedback.cc`, `scripts/run-failure-feedback-evaluation.sh`, and `scripts/extract-failure-feedback-metrics.py`. Its commands and version history are documented in the [project log](docs/project-log.md).

## 10. Repository guide

| Path | Purpose |
|---|---|
| `simulations/aodv-udp-baseline.cc` | Initial three-node baseline |
| `simulations/aodv-four-node.cc` | Initial alternate-relay baseline |
| `simulations/relay-live-scoring.cc` | Live scoring verification stage |
| `simulations/relay-forwarding-prototype.cc` | Initial selector-controlled forwarding |
| `simulations/relay-probe-selection.cc` | Regular neighbour-probe selection |
| `simulations/relay-onward-ablation.cc` | Onward-verification component experiment |
| `simulations/relay-unicast-validation.cc` | Unicast onward-validation stage |
| `simulations/relay-failure-feedback.cc` | Failure-feedback implementation and component comparison |
| `simulations/relay-monitoring-control.cc` | Current plain/monitored AODV and STA-RS comparison |
| `scripts/` | Experiment runners and metric extraction |
| `plots/` | Gnuplot figure definitions |
| `results/` | Preserved trials, logs, routing snapshots, data, and figures |
| `docs/project-log.md` | Chronological methodology, debugging, and experiment history |
| `docs/adaptive-routing-design.md` | Earlier design document; consult its revision status alongside this README |

Earlier trials remain useful development evidence. Their configurations and figures should not be relabelled as results of the latest implementation.

## 11. Submission status

| Deliverable | Status |
|---|---|
| Project overview and problem statement | Documented here |
| STA-RS implementation and component evidence | Complete for the controlled prototype |
| Repeated evaluation against standard AODV | Plain and monitored controls evaluated |
| Analytical results with units | PDR, goodput, delay, and custom monitoring payload documented |
| Gnuplot figures | Current summary, goodput, delay curves, and component comparison available |
| Foundation-paper references and conceptual mapping | Added; full-paper methodology review still pending |
| Explanation of current plain-AODV zero-delivery runs | Pending verification |
| Reproduction from preserved results | Commands and plot inputs available; preparation-script consolidation pending |
| Final presentation and walkthrough review | This README is the walkthrough; presentation packaging remains |

Energy modelling, larger networks, additional traffic loads, and total network-overhead instrumentation are possible extensions, not completed achievements.

## 12. References

### Foundation papers

1. M. Y. Arafat, S. Pan, and E. Bak, **“An Adaptive Reinforcement Learning-Based Mobility-Aware Routing for Heterogeneous Wireless Body Area Networks,”** *IEEE Sensors Journal*, 24(19), pp. 31201–31214, 2024. [DOI: 10.1109/JSEN.2024.3440412](https://doi.org/10.1109/JSEN.2024.3440412). [Author publication record](https://research.ucc.ie/en/publications/an-adaptive-reinforcement-learning-based-mobility-aware-routing-f/).
2. S. S. Agrawal and R. Rathi, **“Topology Control Using Optimized Clustering Scheme in Mobile Ad Hoc Network,”** *International Journal of Networked and Distributed Computing*, 12, pp. 119–130, 2024. [DOI: 10.1007/s44227-024-00020-5](https://doi.org/10.1007/s44227-024-00020-5).
3. **“An adaptive congestion and energy aware multipath routing scheme for mobile ad-hoc networks through stable link prediction,”** *Measurement: Sensors*, 30, article 100926, 2023. [DOI: 10.1016/j.measen.2023.100926](https://doi.org/10.1016/j.measen.2023.100926). [Publisher record](https://www.sciencedirect.com/science/article/pii/S2665917423002623). Author details should be checked against the paper before the final bibliography is submitted.

Publication details and high-level methods above were checked against publisher and author records. Paper-specific performance claims are not presented as results of this project, and the exact STA-RS scoring rules are not attributed to these papers without an equation-level match.

### Implementation and experimental evidence

The project uses the local **ns-3.46** AODV, internet, Wi-Fi, mobility, and applications modules. Version-specific C++ headers and source were used to check trace signatures and routing APIs. Python performs metric extraction; Gnuplot produces the figures.

- [Latest monitoring-control metrics and definitions](results/relay-monitoring-control/repeated-9arhKr/metrics/)
- [Failure-feedback component metrics](results/relay-failure-feedback/repeated-wuKU9x/metrics/)
- [Detailed project log](docs/project-log.md)

All numerical project results in this README refer to the preserved experiment outputs, not to the cited papers' simulations.
