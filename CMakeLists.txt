cmake_minimum_required(VERSION 3.14)
project(logarithmic_merging CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release)
endif()
if(MSVC)
  add_compile_options(/W4 /utf-8)
else()
  add_compile_options(-Wall -Wextra -pedantic)
endif()

add_library(irindex
  src/index_io.cpp
  src/memory_index.cpp
  src/dynamic_base.cpp
  src/merge.cpp
  src/aux_main.cpp
  src/logarithmic.cpp)
target_include_directories(irindex PUBLIC include)

foreach(tool build_dynamic lookup verify gen_corpus)
  add_executable(${tool} tools/${tool}.cpp)
  target_link_libraries(${tool} PRIVATE irindex)
endforeach()

# ---- Tests ------------------------------------------------------------------
# The suite is split by name into independent groups so `ctest -j` can run them
# in parallel. Each group gets its own scratch directory.
#   ctest -L tiny    12-document corpus, instant
#   ctest -L large   50,000-document corpus, generated on first use
enable_testing()
add_executable(test_main tests/test_main.cpp)
target_link_libraries(test_main PRIVATE irindex)

set(LARGE_CORPUS ${CMAKE_BINARY_DIR}/corpus_50k.txt)
add_test(NAME large.generate_corpus COMMAND gen_corpus ${LARGE_CORPUS} 50000)
set_tests_properties(large.generate_corpus PROPERTIES FIXTURES_SETUP large_corpus LABELS large)

set(GROUP_merge  "provided merge")
set(GROUP_aux    "provided aux")
set(GROUP_log    "log: lookup")
set(GROUP_cost   "log: merges write")
foreach(group merge aux log cost)
  add_test(NAME tiny.${group}
    COMMAND test_main ${CMAKE_SOURCE_DIR}/data/tiny.txt
            ${CMAKE_BINARY_DIR}/test_work/tiny_${group} ${GROUP_${group}})
  set_tests_properties(tiny.${group} PROPERTIES LABELS tiny)

  add_test(NAME large.${group}
    COMMAND test_main ${LARGE_CORPUS}
            ${CMAKE_BINARY_DIR}/test_work/large_${group} ${GROUP_${group}})
  set_tests_properties(large.${group} PROPERTIES
    LABELS large FIXTURES_REQUIRED large_corpus TIMEOUT 1200)
endforeach()
