![Logarithmic Merging: write less, search anytime. Up to 9.1× fewer postings written.](docs/images/hero-banner.jpg)

# 📚 Logarithmic Merging in C++

[![CI](https://img.shields.io/github/actions/workflow/status/ahmadessawii06/logarithmic-merging-cpp/ci.yml?branch=main&style=for-the-badge&label=CI&logo=githubactions&logoColor=white)](https://github.com/ahmadessawii06/logarithmic-merging-cpp/actions/workflows/ci.yml)
![C++17](https://img.shields.io/badge/C%2B%2B-17-101B45?style=for-the-badge&logo=cplusplus&logoColor=white)
![CMake](https://img.shields.io/badge/CMake-3.14%2B-24388F?style=for-the-badge&logo=cmake&logoColor=white)
![Information Retrieval](https://img.shields.io/badge/Information-Retrieval-C46A0A?style=for-the-badge)

> **Write less. Search anytime.** 🔎

A search index on disk that keeps growing while you search it. Instead of rewriting everything each time new documents arrive, it only merges boxes of the same size.

| 📄&nbsp;Documents | 🗂️&nbsp;Postings | ✍️&nbsp;Fewer&nbsp;writes | ⚡&nbsp;Faster&nbsp;build | ✅&nbsp;Tests |
| :---: | :---: | :---: | :---: | :---: |
| **50,000** | **5.68M** | **up to 9.1×** | **up to 1.6×** | **12** |

*A posting is one (word, document) pair.*

---

## ✨ Key Features

- 📦 **Smart merging**: only boxes of the same size are merged.
- 🔎 **Always searchable**: results are complete at any moment, even right after a write.
- 🧹 **Self-cleaning**: old files are deleted as soon as they are merged.
- ✅ **Checked results**: every final index is compared with a simple reference index.
- 📊 **Measured, not guessed**: compared with the simpler approach at four memory sizes.

## ⚙️ How It Works

New documents collect in memory. When `n` postings are in, they land on disk as one box. Two boxes of the same size become one box twice as big, exactly like **adding 1 to a binary number**.

| ✍️&nbsp;Write | Binary | 📦&nbsp;Boxes on disk |
| :---: | :---: | :--- |
| 1 | `0001` | `n` |
| 2 | `0010` | `2n` |
| 3 | `0011` | `2n` + `n` |
| 4 | `0100` | `4n` |
| 7 | `0111` | `4n` + `2n` + `n` |
| 8 | `1000` | `8n` |

🧠 The core is about 100 lines: [`src/logarithmic.cpp`](src/logarithmic.cpp)

## 🏆 Results

![Postings written by both approaches. Logarithmic merging writes 9.1×, 5.4×, 3.5× and 2.5× fewer as memory grows from 50,000 to 400,000 postings.](docs/images/results-banner.jpg)

| Memory (n) | ⏱️&nbsp;Auxiliary + main | ⏱️&nbsp;Logarithmic | 📦&nbsp;Most boxes on disk |
| :---: | :---: | :---: | :---: |
| 50,000 | 27.6 s | **17.2 s** | 6 |
| 100,000 | 16.1 s | **12.2 s** | 5 |
| 200,000 | 10.2 s | **8.4 s** | 4 |
| 400,000 | 6.6 s | **5.9 s** | 3 |

*Full build time, including the final merge. Intel Core i7-13620H, 16 GB RAM, Windows, g++ 14.2.*

> ⚖️ **The price:** a search may read up to 6 boxes on disk instead of 1. Search speed itself was not measured.

📖 [Full Report](docs/report.pdf) · 📈 [Raw Results](results/) · 🖼️ [Detailed Charts](docs/figures/)

---

## 🚀 Getting Started

**Requirements:** CMake 3.14+ · a C++17 compiler

### 1️⃣ Clone and build

```bash
git clone https://github.com/ahmadessawii06/logarithmic-merging-cpp.git
cd logarithmic-merging-cpp
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 4
```

> 🪟 **Windows:** with MinGW, add `-G "MinGW Makefiles"` to the first `cmake` command. With Visual Studio, build with `--config Release` and find the programs in `build\Release\`.

### 2️⃣ Build an index and search it

```bash
./build/build_dynamic log data/tiny.txt work 20 work/index
./build/lookup work/index brutus caesar
```

```text
71 terms in dictionary
brutus (df=4): 1 2 8 12
caesar (df=4): 1 2 11 12
```

🎉 `brutus` is in documents 1, 2, 8 and 12.

### 3️⃣ Run the tests

```bash
ctest --test-dir build -L tiny --output-on-failure         # instant
ctest --test-dir build --parallel 4 --output-on-failure    # adds the 50,000 documents
```

With Visual Studio, add `-C Release`.

![Terminal showing 12 passed, 0 failed](docs/screenshots/07-tests-50k.png)

<details>
<summary><b>🧪 Reproduce the experiments</b></summary>

```bash
scripts/run_experiments.sh           # Linux, macOS, Git Bash
python scripts/plot_results.py       # redraws the charts (needs matplotlib)
```

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_experiments.ps1
```

The scripts generate the 23 MB collection if it is missing, and overwrite the files in `results/`. The numbers above come from GCC. MSVC generates a slightly different collection, so its counts differ by a fraction of a percent.

</details>

## 📁 Project Structure

```text
logarithmic-merging-cpp/
├── include/ir/     # Public headers
├── src/            # Library, logarithmic.cpp is the core
├── tools/          # build_dynamic, lookup, verify, gen_corpus
├── tests/          # Test suite
├── scripts/        # Experiments and charts
├── results/        # Measured data and logs
├── docs/           # Report, images and screenshots
└── assignment/     # Original brief and starter code
```

---

## 👥 Credits

| | |
| --- | --- |
| 🧠 **My work** | The `LogarithmicIndex` class, the experiments and analysis, the charts, the parallel test setup and CI |
| 🎓 **Starter code** | Index format, k-way merge, baseline index, command-line tools and tests, from an Information Retrieval course: [`assignment/`](assignment) |
| 📘 **Reference** | Manning, Raghavan and Schütze, [*Introduction to Information Retrieval*](https://nlp.stanford.edu/IR-book/), §4.5 and §5.3.1 |

Found it useful? Leave a ⭐ [on the repo](https://github.com/ahmadessawii06/logarithmic-merging-cpp), or [report a bug or an idea](https://github.com/ahmadessawii06/logarithmic-merging-cpp/issues).

**Small boxes. Big savings.** 📦
