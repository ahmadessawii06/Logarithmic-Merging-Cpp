# Logarithmic Merging in C++

[![CI](https://github.com/ahmadessawii06/logarithmic-merging-cpp/actions/workflows/ci.yml/badge.svg)](https://github.com/ahmadessawii06/logarithmic-merging-cpp/actions/workflows/ci.yml)
![C++17](https://img.shields.io/badge/C%2B%2B-17-00599C?logo=cplusplus)
![CMake](https://img.shields.io/badge/CMake-3.14%2B-064F8C?logo=cmake)

An on-disk inverted index that stays searchable while documents keep arriving. It implements **logarithmic merging** (*Introduction to Information Retrieval*, §4.5, Fig. 4.7) and measures it against the simpler auxiliary + main index policy.

On 50,000 documents (5.68 M postings), logarithmic merging writes **2.5× to 9.1× fewer postings** than the baseline. The price is that a query may have to read up to 6 on-disk indexes instead of 1.

![Cumulative write cost of both policies at n = 100,000](docs/figures/cumulative-write-cost.png)

## How it works

New documents go into an in-memory index `Z0` that holds at most `n` postings. When it fills up, it is flushed to disk. The two policies differ in what happens next:

| Policy | On flush | Write cost | Indexes read per query |
|---|---|---|---|
| Auxiliary + main | Rewrite the whole main index | O(T² / n) | `Z0` + 1 |
| **Logarithmic merging** | Merge only with indexes of the same size | O(T log(T / n)) | `Z0` + at most ⌊log₂(flushes)⌋ + 1 |

Logarithmic merging keeps generations `I0, I1, I2, …`, where `Ii` holds up to 2ⁱ·n postings. A flush behaves like **adding 1 to a binary counter**: the new batch is the carry, and it merges upward until it finds an empty level.

| Flush | Binary | Indexes on disk | Merges in this flush |
|---:|:---:|---|---:|
| 1 | `0001` | I0 | 0 |
| 2 | `0010` | I1 | 1 |
| 3 | `0011` | I1, I0 | 0 |
| 4 | `0100` | I2 | 2 |
| 7 | `0111` | I2, I1, I0 | 0 |
| 8 | `1000` | I3 | 3 |

- **Lookup** unions the postings from `Z0` and every existing generation, so results are complete at any moment, including right after a flush.
- **Finalize** combines all generations with a single k-way merge instead of pairwise merges, so the oldest postings are not rewritten repeatedly.
- **Cleanup** deletes merged inputs immediately, and the destructor removes any generation that is left.

The implementation is about 100 lines: [`src/logarithmic.cpp`](src/logarithmic.cpp).

## Quick start

You need CMake 3.14+ and a C++17 compiler.

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 4
ctest --test-dir build -L tiny --output-on-failure
```

On Windows with MinGW, add `-G "MinGW Makefiles"` to the first command. With Visual Studio, build with `--config Release`, test with `-C Release`, and find the programs in `build\Release\`.

Build an index, check it, and query it:

```bash
./build/build_dynamic log data/tiny.txt work 20 work/index
./build/verify data/tiny.txt work/index
./build/lookup work/index brutus caesar
```

```text
OK: 71 terms match the reference index
71 terms in dictionary
brutus (df=4): 1 2 8 12
caesar (df=4): 1 2 11 12
```

## Results

Collection: 50,000 synthetic documents with Zipf-distributed terms, 5,678,185 postings. Costs count postings written before the final merge, so they do not depend on the machine.

| n | Aux + main | Logarithmic | Reduction | Max. indexes on disk (log) | Time, aux | Time, log |
|---:|---:|---:|---:|---:|---:|---:|
| 50,000 | 327.3 M | 36.0 M | **9.1×** | 6 | 27.6 s | 17.2 s |
| 100,000 | 165.0 M | 30.4 M | **5.4×** | 5 | 16.1 s | 12.2 s |
| 200,000 | 86.6 M | 24.8 M | **3.5×** | 4 | 10.2 s | 8.4 s |
| 400,000 | 47.2 M | 19.2 M | **2.5×** | 3 | 6.6 s | 5.9 s |

<sub>Times include the final merge. Intel Core i7-13620H, 16 GB RAM, Windows, g++ 14.2, Release build.</sub>

![Total postings written by policy and auxiliary index size](docs/figures/total-write-cost.png)

- **The smaller the memory budget, the bigger the gain.** Halving `n` roughly doubles the baseline's cost, but adds only about one more level of merging to the logarithmic index.
- **Run time improves less than write cost** (1.1× to 1.6×), because tokenizing and in-memory indexing cost the same under both policies.
- **Queries pay for it.** The number of on-disk indexes follows the 1-bits of the flush counter, as shown below. Query latency itself was not measured.

![Number of on-disk indexes over time for logarithmic merging](docs/figures/disk-indexes.png)

The raw data is in [`results/`](results), and the full write-up is in [`docs/report.pdf`](docs/report.pdf).

### Reproduce the experiments

```bash
scripts/run_experiments.sh           # Linux, macOS, Git Bash
python scripts/plot_results.py       # redraws the figures (needs matplotlib)
```

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_experiments.ps1
```

The scripts generate the 23 MB collection if it is missing and check every final index against a naive reference index. They overwrite the files in `results/`.

> [!NOTE]
> The generator uses a fixed seed, but C++ standard libraries implement random distributions differently. The numbers above come from GCC's libstdc++. MSVC produces a slightly different collection (5,682,182 postings), so its counts differ by a fraction of a percent.

## Tests

```bash
ctest --test-dir build --parallel 4 --output-on-failure    # both collections, about a minute
```

The 12 tests run on a 12-document collection and on the full 50,000-document one. They check that:

- lookups are correct while documents are being added: every term after every document on the small collection, sampled on the large one;
- the set of generations matches the flush count in binary;
- the final index is identical to the reference index;
- logarithmic merging never writes more than the baseline.

## Project structure

```text
include/ir/     Public headers: index format, k-way merge, dynamic index classes
src/            Library; logarithmic.cpp is the core of this project
tools/          build_dynamic, lookup, verify, gen_corpus
tests/          Test suite
scripts/        Experiment runners and plotting
results/        Measured data: summary, per-flush traces, logs
docs/           Report, figures, screenshots
assignment/     Original course brief and starter code, unmodified
```

An index is a pair of files: `.dict` (text: term, document frequency, offset, length) and `.post` (docID gaps in variable-byte encoding).

## Screenshots

**All 12 tests passing on the 50,000-document collection**

![Terminal showing 12 passed, 0 failed](docs/screenshots/07-tests-50k.png)

**Experiment run, with every index verified**

![Terminal showing the experiment results table](docs/screenshots/08-experiments.png)

<details>
<summary>More: environment, build, and tests before and after the implementation</summary>

**Environment**

![CPU, memory and compiler version](docs/screenshots/01-environment.png)

**Configure and build**

![CMake configure output](docs/screenshots/02-cmake-configure.png)
![Build output](docs/screenshots/03-build.png)

**Before the implementation: 8 passed, 4 failed**

![Test run before the implementation](docs/screenshots/04-tests-before-implementation.png)

**After: 12 passed on the small collection**

![Test run after the implementation](docs/screenshots/05-tests-tiny.png)

**Generating the large collection**

![gen_corpus output](docs/screenshots/06-generate-corpus.png)

</details>

## Credits

This started as an Information Retrieval course assignment. The original brief and starter code are in [`assignment/`](assignment). The starter code provided the index format, k-way merge, baseline index, command-line tools and tests. My work is the `LogarithmicIndex` class in `src/logarithmic.cpp`, along with the experiments and their analysis, the plots, the parallel test setup and CI.

Reference: C. D. Manning, P. Raghavan, H. Schütze, [*Introduction to Information Retrieval*](https://nlp.stanford.edu/IR-book/), Cambridge University Press, 2008, §4.5 and §5.3.1.
