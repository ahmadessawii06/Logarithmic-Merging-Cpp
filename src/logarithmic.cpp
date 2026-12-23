// logarithmic.cpp — logarithmic merging (IIR Figure 4.7, LMERGEADDTOKEN).
//
// On-disk generations I0, I1, I2, ... are kept in gen_, where Ii combines 2^i
// flushed batches (at most 2^i * n postings) and "" marks a vacant level.
// Flushing Z0 is incrementing a binary counter: the new batch is a carry that
// merges with every occupied level until it reaches a vacant one. Before
// finalize(), generation_mask() therefore equals the number of flushes.
//
// Higher levels always hold older documents, so inputs go to merge_indexes
// oldest first; docID ranges are then disjoint and lists are just appended.
#include "ir/dynamic.hpp"

namespace ir {

LogarithmicIndex::~LogarithmicIndex() {
    for (const std::string& base : gen_) {
        if (!base.empty()) {
            readers_.forget(base);
            remove_index(base);
        }
    }
}

void LogarithmicIndex::flush() {
    if (z0_.empty()) return;

    std::string carry = new_temp_name();
    z0_.write_to(carry);
    z0_.clear();

    for (std::size_t i = 0; ; ++i) {
        if (i == gen_.size()) gen_.emplace_back();
        if (gen_[i].empty()) {
            gen_[i] = carry;
            return;
        }

        std::string merged = new_temp_name();
        // The existing generation contains older documents than the carry.
        merge_indexes({gen_[i], carry}, merged);
        stats_.merges++;

        readers_.forget(gen_[i]);
        readers_.forget(carry);
        remove_index(gen_[i]);
        remove_index(carry);
        gen_[i].clear();
        carry = merged;
    }
}

PostingsList LogarithmicIndex::lookup(const std::string& term) const {
    PostingsList result = z0_.lookup(term);
    for (const std::string& base : gen_) {
        if (!base.empty()) {
            result = union_postings(result, disk_lookup(readers_, base, term));
        }
    }
    return result;
}

void LogarithmicIndex::finalize(const std::string& out_base) {
    flush();

    std::vector<std::string> inputs;
    // Higher occupied levels contain older documents.
    for (auto it = gen_.rbegin(); it != gen_.rend(); ++it) {
        if (!it->empty()) inputs.push_back(*it);
    }

    if (inputs.empty()) {
        write_empty_index(out_base);
    } else if (inputs.size() == 1) {
        readers_.forget(inputs.front());
        rename_index(inputs.front(), out_base);
    } else {
        merge_indexes(inputs, out_base);
        stats_.merges++;
        for (const std::string& base : inputs) {
            readers_.forget(base);
            remove_index(base);
        }
    }
    gen_.clear();
}

std::size_t LogarithmicIndex::disk_indexes() const {
    std::size_t count = 0;
    for (const std::string& base : gen_) {
        if (!base.empty()) ++count;
    }
    return count;
}

std::uint64_t LogarithmicIndex::generation_mask() const {
    std::uint64_t mask = 0;
    // A uint64_t can represent generation levels 0 through 63.
    for (std::size_t i = 0; i < gen_.size() && i < 64; ++i) {
        if (!gen_[i].empty()) mask |= (std::uint64_t{1} << i);
    }
    return mask;
}

}  // namespace ir
