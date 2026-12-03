---
name: debug-envsim-e2e-tests
description: "Reference for debugging ASTAS/env_simulator end-to-end tests: Bazel/optestrunner arguments, artifact locations, SCM debug-value APIs, and qsv commands for simulation output."
---

# env_simulator E2E debugging reference

## Locations

| Resource                   | Usual location                                                               |
| -------------------------- | ---------------------------------------------------------------------------- |
| Bazel workspace            | `~/projects/ddad/`                                                           |
| Simulator checkout         | `<ddad>/tools/env_simulator/`                                                |
| E2E targets                | `<simulator>/e2e_tests/BUILD`                                                |
| Test definitions/resources | `<simulator>/ExampleData/E2EOpTestArtifacts/<group>/Resources/`              |
| Retained E2E batches       | `~/simulation_outputs/e2e-tests/`                                            |
| Bazel reports              | `<ddad>/bazel-testlogs/tools/env_simulator/e2e_tests/<target>/test.outputs/` |

Paths below are relative to the simulator checkout unless marked otherwise. Bazel commands run from the ddad root. The standard build configuration is `--config=env_simulator_release`.

`~/simulation_outputs/` contains results retained by the user. The user's E2E retention workflow reorganizes the runner's files (for example, flattening invocation directories) without changing their contents. Also save artifacts and test output from agent-run tests there; for E2E tests, use new batch directories under `~/simulation_outputs/e2e-tests/` without overwriting existing results.

## Runners and selection

### Target discovery

`bazel query` discovers Bazel targets and build metadata, not individual test selections. `bazel query --output=build <target>` exposes the JSON filegroup; querying that filegroup exposes its source path. Test names are in the JSON's `tests` object.

### Run-command test selection

The following are pytest/optestrunner arguments passed after `--` in `bazel run <target> -- ...`, not arguments to `bazel query`. Names beginning with `DISABLED_` case-insensitively are excluded by the runner.

| Run argument                                             | Purpose                                                                                                     |
| -------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| `--deselect=<workspace-relative-json-path>::<test-name>` | Node-ID-prefix exclusion, including nested configuration items; repeat for unselected tests                 |
| `--collect-only`                                         | Shows collected items and the resulting selection without executing simulations                             |
| `-k <single-name>`                                       | Optional coarse name/keyword filter; use deselections to avoid using compound, space-containing expressions |

### Bazel commands

```bash
# Discover targets.
bazel query --output=label_kind '//tools/env_simulator/e2e_tests:all'

# Replace placeholders with resolved values.
tmp_target='//tools/env_simulator/e2e_tests:<target>'
tmp_json='tools/env_simulator/ExampleData/E2EOpTestArtifacts/<group>/Resources/test_<group>.json'
tmp_artifacts='/absolute/path/to/unique/batch/E2E-Artifacts'
tmp_deselections=(
  "--deselect=$tmp_json::UnselectedTestA"
  "--deselect=$tmp_json::UnselectedTestB"
)

# Include every relevant unselected test in the array above.
bazel build --config=env_simulator_release "$tmp_target"

# Preview test selection through the runner, not through bazel query.
bazel run --config=env_simulator_release "$tmp_target" -- \
  --collect-only "${tmp_deselections[@]}"

# Execute the selected tests through the runner.
bazel run --config=env_simulator_release "$tmp_target" -- \
  --store-artifacts -vvv "--artifacts-path=$tmp_artifacts" \
  "${tmp_deselections[@]}"

# Execute a whole target without Bazel test-result caching.
bazel test --config=env_simulator_release "$tmp_target" \
  --nocache_test_results --test_output=errors
```

### Standalone CLI (without E2E assertions)

```bash
# From the ddad root.
bazel build --config=env_simulator_release \
  //tools/env_simulator/astas_cli:astas_cli \
  //tools/env_simulator/modules/stochastic_cognitive_model:create_fmu_zip

# Prepared configuration: scenario/common resources, AlgorithmScm.fmu,
# and resolved plugin/resource/output paths.
tmp_config='/absolute/path/to/prepared/configuration'
tmp_output='/absolute/path/to/unique/output'
mkdir -p "$tmp_output"

tmp_cli_args=(
  -t 100                                        # Simulation step length in milliseconds.
  -r 0                                          # Initial random seed.
  -n 1                                          # Number of simulation runs.
  -s "$tmp_config/Scenarios/XOSC/Scenario.xosc" # Scenario file to execute.
  -d "$tmp_config"                              # ASTAS data/configuration directory.
  -p "$tmp_output"                              # Simulation results directory.
  -l "$tmp_output"                              # Log-file directory.
  -o "$tmp_output/output.mcap"                  # Enable trace recording to this MCAP file.
)

bazel run --config=env_simulator_release \
  //tools/env_simulator/astas_cli:astas_cli -- \
  "${tmp_cli_args[@]}"
```

### Additional command reference

`~/nix-work-config/modules/neovim/neovim-config/lua/tasks/env_simulator/` contains the user's working examples: `e2e_tests.lua` supplies selection arguments, standalone configuration/FMU preparation, and artifact-retention/merging commands; `utils.lua` lists build configurations and repository overrides. Its artifact postprocessing explains the retained directory layout; plain `bazel run` does not perform it.

## Artifact reference

| Artifact                                         | Contents                                                          |
| ------------------------------------------------ | ----------------------------------------------------------------- |
| `console_output.txt`, `stdout.txt`, `stderr.txt` | Selection, exit status, tracebacks, simulator messages            |
| HTML/JSON test report                            | Expanded test items, query results, actual/required success rates |
| `opTestrunnerInfo.json`                          | Invocation settings and simulator command                         |
| `simulationOutput.xml`                           | Runs, seeds, agents, metadata, events                             |
| `Cyclics_Run_*.csv`                              | Merged per-run time series                                        |
| `run*/entity*/AlgorithmScm/Cyclics.csv`          | Detailed per-entity SCM output                                    |
| `run*/entity*/AlgorithmScm/Perception.csv`       | Perceived entities and attributes                                 |
| `DriverSimulationOutput.xml`                     | Additional driver output, where present                           |
| Component/runtime logs                           | Runtime diagnostics and warning timestamps                        |
| Scenario, map, profiles, configuration files     | Inputs actually used                                              |
| `.orig` files                                    | Preserved pre-merge output, where present                         |
| `.mcap` files                                    | Recorded data for supported visualization tools                   |

Run padding, entity IDs, module directories, and signal names vary. A JSON test can expand into multiple configurations and multiple invocations; report-level passes can reflect a success-rate threshold rather than every invocation passing.

Assertions use processed data, which can include type conversions, joins, and missing values filled with earlier samples. Raw CSV output may therefore differ from the data evaluated by the test.

## SCM debug-value API

Schematic call from code with writable mental-model access:

```cpp
mentalModel.AddDebugValue("TMP.Decision.TMP_DecisionInputDistance", std::to_string(inputDistance.value()));
```

API characteristics:

- Values are strings; names and numeric formatting are supplied by the caller.
- Numeric formatting determines visible precision; `std::to_string` can hide small differences.
- Reusing a key overwrites its previous value.
- A value updates only when its `AddDebugValue` call executes. The map retains the last value between calls, so simulation steps that do not execute that call can publish outdated values. A value present in a row is not necessarily a measurement from that step.
- Use `.`-separated namespaces starting with `TMP` to group related values, for example `TMP.Decision.TMP_DecisionInputDistance`.
- Make the name's final component self-contained, for example, `TMP_DecisionInputDistance`.
- This is an SCM API, not a simulator-wide interface. Other modules have their own publishers/loggers.

Publisher/API discovery:

```bash
rg -n 'AddDebugValue|GetDebugValues|SendDriverSimulationOutput' \
  modules/stochastic_cognitive_model/module/driverHighway
rg -n '<signal-name>' modules astas_core astas_cli
```

## CSV tools: qsv

`qsv headers`, `input`, `select`, `luau filter`, `cat rowskey`, `sqlp`, and `stats` cover common inspection and aggregation.

### Headers, columns, time window

```bash
# tmp_csv is the discovered CSV path; entity 00 and times are illustrative.
qsv headers "$tmp_csv" | head -n 80
qsv input --trim-fields --trim-headers "$tmp_csv" |
  qsv select '/^Timestep$|^00:(Velocity|Acceleration)$/' |
  qsv luau filter 'tonumber(Timestep)>=1000 and tonumber(Timestep)<=3000'
```

### Aggregation with source-run identity

```bash
# tmp_batch contains CSVs with compatible schemas.
qsv cat rowskey --group fstem --group-name run "$tmp_batch"/Cyclics_Run_*.csv |
  qsv input --trim-fields --trim-headers |
  qsv select '/^run$|^Timestep$|^00:Velocity$/' |
  qsv sqlp - 'SELECT run, COUNT(*) AS samples, MIN("00:Velocity") AS min_v, MAX("00:Velocity") AS max_v FROM _t_1 GROUP BY run ORDER BY run'
```

### Explicit table names for joins

```bash
qsv sqlp SKIP_INPUT \
  "SELECT a.Timestep, a.\"00:Velocity\" AS before_v, b.\"00:Velocity\" AS after_v
   FROM read_csv('$tmp_before') AS a
   INNER JOIN read_csv('$tmp_after') AS b ON a.Timestep = b.Timestep"
```

This example assumes one run/entity per input and unique timestamps. Explicit `read_csv` aliases avoid inferred table-name collisions from temporary files sharing a stem.

Tool/data properties:

- `input --trim-fields --trim-headers` removes leading spaces found in some outputs.
- Regex `select` preserves source column order, not regex-expression order.
- `Timestep` commonly uses milliseconds; producing code/configuration defines the units.
- SQL `IS NULL` handles missing values; `value <> expected` does not include nulls.
- Temporal SQL supports partitioning by run/entity and ordering by timestamp.
- For known CSVs with temporary extensions, `qsv stats` accepts stdin; narrowly scoped `QSV_SKIP_FORMAT_CHECK=1` bypasses filename format detection.
- Sentinels, validity flags, enum encodings, and unit conversions are defined by signal-producing code.
