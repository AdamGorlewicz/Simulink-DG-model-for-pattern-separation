# Temporal pattern separation in a dentate gyrus microcircuit

This MATLAB/Simulink model asks how a small inhibitory circuit transforms the timing of partly overlapping input spike trains. A common stimulus drives 20 dentate granule cells (GCs) and two parvalbumin-positive interneurons (PV1 and PV2). The simulation records individual GC responses and a population field-potential proxy. The analysis compares input and output spike-train correlations for each GC.

The stimulation and analysis follow the temporal pattern separation paradigm of Madar et al. (2019). The circuit draws on the lateral inhibition hypothesis studied by Espinoza et al. (2018) and Guzman et al. (2019). Temporal decorrelation and competitive selection of active cells are separate outcomes. Establishing winner-take-all dynamics would require examining recruitment across cells and testing how it changes when feedback is perturbed.

## Running the model

The model was saved in MATLAB/Simulink R2019b. The initialisation script uses `normrnd` from Statistics and Machine Learning Toolbox. Place the following files in the MATLAB working folder or on the MATLAB path.

| File | Role |
|---|---|
| `pattern_separation.slx` | Network, stimulus generator, synaptic currents and signal logging |
| `simulation.m` | Parameters, input loading, simulation loops and analysis calls |
| `inputsets.mat` | Input spike trains |
| `plot_inputset.m`, `data_binning.m` | Input visualisation, binning and input correlations |
| `create_datasets.m`, `Routput.m` | Response assembly and output correlations |

The script calls `sim("pattern_separation")`. Use the filenames in the table when copying the project into MATLAB. The `.slxc` file is a generated cache.

Start in a clean workspace. For reproducible MATLAB parameter draws, set a seed before running the script.

```matlab
rng(1, 'twister')
simulation
```

Simulink random-number blocks also have their own seeds. Record those settings alongside the MATLAB seed when comparing runs.

## Input and trial structure

The script loads five variables from `inputsets.mat` in order: `inputset_020`, `inputset_040`, `inputset_060`, `inputset_080` and `inputset_100`. Each is expected to contain five rows of 2,000 binary samples. A row is one stimulation train and a column is one time step. The script measures the actual input correlations from the data.

The pattern generator reads `inputset(trace, sampleIndex)`. The fixed-step configuration starts at 1 and stops at `simulationtime = 2000`, with `stepsize = 1`. The model uses milliseconds as its time unit. Each train is simulated separately.

| Loop | Default | What varies |
|---|---:|---|
| Input set | 5 | The set of stimulus patterns |
| Repetition | 10 | New tables of synaptic parameters |
| Train | 5 | The row selected by `trace` |

## Circuit architecture

The direct stimulus recruits both GCs and PV cells. A PV cell can therefore provide feedforward inhibition before GC feedback arrives. GC spikes provide a second source of excitation to the PV cells. The table gives the actual routing in the supplied model, using one-based GC indices.

| Interneuron | GCs providing excitation | GCs receiving inhibition | Reciprocally connected GCs |
|---|---|---|---|
| PV1 | 2, 4, 6, 8, 10, 11, 13, 15, 17, 19 | 1 and 11–20 | 11, 13, 15, 17, 19 |
| PV2 | 1, 3, 5, 7, 9, 12, 14, 16, 18, 20 | 1–11 | 1, 3, 5, 7, 9 |

Each GC excites one PV cell. GCs 1 and 11 receive inhibition from both PV cells. For example, GC13 excites PV1, which can inhibit GC13 itself (recurrent inhibition) and GC12 (lateral inhibition).

Across the 40 possible GC–PV pairs, 10 are reciprocal, 12 have only a PV-to-GC connection, 10 have only a GC-to-PV connection and 8 are unconnected. The ratio of inhibitory-only to reciprocal pairs is therefore **1.2:1**. This counts connected pairs, independently of synaptic strength. Espinoza et al. reported 296 inhibitory-only and 32 reciprocal pairs (9.25:1, Fig. 3h). The present circuit is a reduced, fixed connectivity model with a higher fraction of reciprocal pairs among inhibitory connections.

## Neuron dynamics

Both cell classes use a two-variable Izhikevich-type model. The voltage variable $v$ describes membrane potential and $u$ describes recovery. The continuous equations underlying the block diagram are

$$
C\frac{dv}{dt}=k(v-v_r)(v-v_t)-u+I_{\mathrm{syn}},
\qquad
\frac{du}{dt}=a[b(v-v_r)-u].
$$

Here $C$ sets the voltage response to current, $k$ scales the quadratic term, $v_r$ is the resting reference and $v_t$ sets the second root of the quadratic. The parameter $a$ controls the recovery rate and $b$ couples recovery to voltage.

| Parameter | GC | PV+ |
|---|---:|---:|
| $C$ (pF), fixed | 70 | 100 |
| $v_r$ (mV) | −75 | −65 |
| $v_t$ (mV) | −55 | −48 |
| $k$ | 0.25 | 0.25 |
| $a$ (ms⁻¹) | 0.025 | 0.025 |
| $b$ (nS) | 0.025 | 0.04 |
| $c$ (mV) | −65 | −65 |
| $d$ (pA) | 6 | 2 |
| Voltage lower limit (mV) | −100 | −100 |

**Spike detection and reset.** The reset function reads the states through Memory blocks. At $v\geq 30$ mV it emits a spike and returns $c$ and $u+d$ to the derivative calculations. Otherwise it returns the incoming states and a zero spike flag. The voltage integrator has an upper limit of 30 mV.

The spike flag also drives the rising-edge reset ports of both integrators. Their initial conditions are $v_r$ and $d$. Thus the reset function’s outputs and the values loaded into the integrators are distinct in this implementation. This distinction matters when comparing traces with a direct numerical implementation of the usual Izhikevich reset rule.

## Synaptic currents

The generators implement an instantaneous onset followed by a **single exponential decay**. Let $s$ be elapsed time on the event timer, $G$ the selected amplitude, $m$ the event multiplier and $\tau$ the selected decay time. The block operations are

$$
g(s)=mG e^{-s/\tau},\qquad
I_{\mathrm{syn}}(s)=g(s)(E_{\mathrm{rev}}-V_{\mathrm{ref}}).
$$

The timer restarts at a trigger. The generator uses one decay trajectory per channel. A subsequent trigger restarts that trajectory, so earlier events have no independent decaying state. A classical alpha function would include a rising factor proportional to $s/\tau$. The implemented exponential reaches its maximum at $s=0$.

The driving force uses fixed reference voltages. Both excitatory generators use `ve1 - vr1`, including the generator on each PV cell. GC inhibition uses `ve2 - vr2`. These choices yield +70 mV for excitation and −15 mV for inhibition. GC neurons receive the sum of the signed excitatory and inhibitory currents.

| Channel | Decay time (ms) | Amplitude parameter | Driving force |
|---|---:|---:|---:|
| GC excitation | 5 ± 0.5 | 15 ± 1.5 | +70 mV |
| GC inhibition | 10 ± 1 | 25 ± 2.5 | −15 mV |
| PV excitation | 6 ± 0.6 | 25 ± 2.5 | +70 mV |

Values are means ± SD of Gaussian draws. Each table contains 500 entries per cell. The model uses a floored random index and a MATLAB Function block to select the decay time and amplitude. Index zero gives zero amplitude. The GC10 and GC20 inhibitory lookup functions both read row 1 of the inhibitory tables in this version.

**Units.** The script labels some amplitude arrays in pA, whereas the generator multiplies their values by a voltage difference. For the product to be in pA with voltage in mV, the amplitude must be interpreted in nS. The table reports the numerical settings. Confirm the intended units before comparing absolute currents with experimental data.

### Coincident inputs

Each PV cell combines the direct stimulus $S$ and the spikes $r_j$ from its presynaptic GC set $P$.

$$
m_{\mathrm{PV}}=S+\sum_{j\in P}r_j.
$$

A positive sum generates a binary trigger. Parallel Memory paths align the trigger and the sum. An enabled subsystem holds the sum and scales the amplitude table. Three coincident unit inputs therefore give a multiplier of three for the selected amplitude. The same arrangement combines the two inhibitory inputs to GC1 and GC11. Single-source inputs use a unit multiplier for an event.

## Population signal

The LFP subsystem computes a distance-weighted sum of the 20 GC and two PV synaptic current signals.

$$
L(t)=\frac{R_e}{4\pi}\sum_{j=1}^{22}\frac{I_j(t)}{N_d(j)}.
$$

The script sets `Re = 230` and draws `Nd` from a Gaussian distribution with mean 10 and SD 5, labelled in µm. The signal serves as a population-level proxy for comparison across simulations.

## Temporal pattern separation

The analysis follows the pooled Pearson-correlation approach in Madar et al. (2019, *Scientific Reports*, Fig. 2b). Each row is binned separately. With 2,000 samples and 2,000 bins, the analysis uses 1 ms bins. For count vectors $x$ and $y$,

$$
\rho(x,y)=\frac{\sum_b(x_b-\bar x)(y_b-\bar y)}
{\sqrt{\sum_b(x_b-\bar x)^2}\sqrt{\sum_b(y_b-\bar y)^2}}.
$$

The input mean uses each distinct pair of stimulus trains once. For each GC, the output mean pools correlations across all repetition combinations of distinct parent trains. If $x_i$ denotes stimulus train $i$ and $y_{i,r}$ its response on repetition $r$, the two means are

$$
R_{\mathrm{in}}=\mathrm{mean}_{i<j}\,\rho(x_i,x_j),
\qquad
R_{\mathrm{out}}=\mathrm{mean}_{i<j,\,r,s}\,\rho(y_{i,r},y_{j,s}).
$$

With five trains and ten repetitions, this gives 10 input pairs and up to 1,000 output pairs per GC. Comparisons between repeated responses to the same train are excluded. The revised analysis helpers omit undefined correlations from the means. A positive difference $R_{\mathrm{in}}-R_{\mathrm{out}}$ indicates temporal decorrelation. The script stores the two coefficients separately.

## Working with results

The script leaves results in the MATLAB workspace. The following examples use the revised `create_datasets.m`, which retains one matrix per GC and input set.

```matlab
setID = 1;
cellID = 3;
trial = simulation_result{setID, 1}(1);
stimulus = trial.stim_rasterplot;
spikes = trial.granulecell3_rasterplot;
voltage = trial.granulecell3_v_scope;
lfp = trial.LFP_signal;

trains = output_datasets{setID}{cellID};
R = output_correlation_matrices{setID}{cellID};
Rin = input_correlation_coefficients{setID};
Rout = output_correlation_coefficients{setID}(cellID);
decorrelation = Rin - Rout;
```

The default dataset has 55 rows. Rows 1–5 contain the stimuli, rows 6–15 contain responses to stimulus 1, and each subsequent ten-row block belongs to the next stimulus. The full 55 × 55 matrix contains input–input, input–output and output–output correlations. Only cross-stimulus response pairs enter the output mean.

## References

- Izhikevich EM (2003). [Simple model of spiking neurons](https://pubmed.ncbi.nlm.nih.gov/18244602/). *IEEE Transactions on Neural Networks*. Neuron model framework.
- Espinoza C et al. (2018). [Parvalbumin-positive interneuron connectivity in dentate gyrus](https://pmc.ncbi.nlm.nih.gov/articles/PMC6214995/). *Nature Communications*. Experimental definitions of inhibitory motifs.
- Guzman SJ et al. (2019). [Fast signaling and focal connectivity of PV+ interneurons ensure efficient pattern separation by lateral inhibition in a full-scale dentate gyrus network model](https://doi.org/10.1101/647800). *bioRxiv* preprint. Circuit inspiration.
- Madar AD, Ewell LA, Jones MV (2019). [Pattern separation of spiketrains in hippocampal neurons](https://doi.org/10.1038/s41598-019-41503-8). *Scientific Reports*.
- Madar AD, Ewell LA, Jones MV (2019). [Temporal pattern separation in hippocampal neurons through multiplexed neural codes](https://doi.org/10.1371/journal.pcbi.1006932). *PLOS Computational Biology*.
