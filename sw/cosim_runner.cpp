#include <array>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <random>
#include <sstream>
#include <string>

#include "golden_matmul.cpp"

// Cycle-accurate hardware model matching rtl/pe_cell.v & rtl/systolic_array_4x4.v
MatINT32 systolic_array_sim(const MatINT8& A, const MatINT8& W) {
    int8_t  a_reg[4][4]    = {};
    int32_t psum_reg[4][4] = {};
    MatINT32 C{};

    // Stream skewed inputs across 12 clock ticks
    for (int t = 0; t < 12; ++t) {
        int8_t  a_next[4][4]    = {};
        int32_t psum_next[4][4] = {};

        for (int r = 0; r < 4; ++r) {
            for (int c = 0; c < 4; ++c) {
                int8_t a_in = 0;
                if (c == 0) {
                    int i = t - r;
             if (i >= 0 && i < 4) a_in = A[i][r];;
                } else {
                    a_in = a_reg[r][c - 1];
                }

                int32_t psum_in = (r == 0) ? 0 : psum_reg[r - 1][c];

                a_next[r][c]    = a_in;
                psum_next[r][c] = psum_in + static_cast<int32_t>(a_in) * static_cast<int32_t>(W[r][c]);
            }
        }

        for (int r = 0; r < 4; ++r) {
            for (int c = 0; c < 4; ++c) {
                a_reg[r][c]    = a_next[r][c];
                psum_reg[r][c] = psum_next[r][c];
            }
        }

        // Capture skewed outputs exiting bottom row (row 3)
        for (int c = 0; c < 4; ++c) {
            int row_idx = t - 3 - c;
            if (row_idx >= 0 && row_idx < 4) {
                C[row_idx][c] = psum_reg[3][c];
            }
        }
    }
    return C;
}

static void append_mat8(std::ostringstream& os, const MatINT8& M) {
    os << "[";
    for (int i = 0; i < 4; ++i) {
        os << "[";
        for (int j = 0; j < 4; ++j)
            os << static_cast<int>(M[i][j]) << (j < 3 ? "," : "");
        os << "]" << (i < 3 ? "," : "");
    }
    os << "]";
}

static void append_mat32(std::ostringstream& os, const MatINT32& M) {
    os << "[";
    for (int i = 0; i < 4; ++i) {
        os << "[";
        for (int j = 0; j < 4; ++j)
            os << M[i][j] << (j < 3 ? "," : "");
        os << "]" << (i < 3 ? "," : "");
    }
    os << "]";
}

int main() {
    int passed = 0;
    int total_tests = 0;

    std::ostringstream json;
    json << "[\n";
    bool first_entry = true;

    auto run_test = [&](const std::string& name, const MatINT8& A, const MatINT8& W) {
        MatINT32 expected = golden_matmul(A, W);
        MatINT32 actual   = systolic_array_sim(A, W);
        bool ok = (expected == actual);

        total_tests++;
        if (ok) passed++;

        if (total_tests <= 5 || total_tests >= 100 || !ok) {
            std::cout << "[TEST " << std::setw(3) << total_tests << "] "
                      << std::left << std::setw(28) << name
                      << std::right << " ... " << (ok ? "PASS" : "FAIL") << "\n";
        }

        if (!first_entry) json << ",\n";
        first_entry = false;

        json << "  {\n"
             << "    \"id\": " << total_tests << ",\n"
             << "    \"name\": \"" << name << "\",\n"
             << "    \"pass\": " << (ok ? "true" : "false") << ",\n"
             << "    \"A\": ";
        append_mat8(json, A);
        json << ",\n    \"W\": ";
        append_mat8(json, W);
        json << ",\n    \"expected\": ";
        append_mat32(json, expected);
        json << ",\n    \"actual\": ";
        append_mat32(json, actual);
        json << "\n  }";
    };

    // 1. Edge cases
    MatINT8 zeros{}, all_min{}, all_max{};
    for (int i = 0; i < 4; ++i)
        for (int j = 0; j < 4; ++j) {
            all_min[i][j] = -128;
            all_max[i][j] = 127;
        }

    run_test("All Zeros", zeros, zeros);
    run_test("Signed Min (-128 x -128)", all_min, all_min);
    run_test("Signed Max (127 x 127)", all_max, all_max);
    run_test("Min x Max (-128 x 127)", all_min, all_max);

    // 2. 100 randomized signed INT8 matrix tests
    std::mt19937 rng(42);
    std::uniform_int_distribution<int> dist(-128, 127);

    for (int n = 0; n < 100; ++n) {
        MatINT8 A{}, W{};
        for (int i = 0; i < 4; ++i)
            for (int j = 0; j < 4; ++j) {
                A[i][j] = static_cast<int8_t>(dist(rng));
                W[i][j] = static_cast<int8_t>(dist(rng));
            }
        run_test("Random Signed INT8 #" + std::to_string(n + 1), A, W);
    }

    json << "\n]\n";

    std::ofstream jf("web/results.json");
    jf << json.str();
    std::ofstream jsf("web/results.js");
    jsf << "window.COSIM_DATA = " << json.str() << ";\n";

    std::cout << "\n====================================\n";
    std::cout << "SUMMARY: " << passed << "/" << total_tests
              << " PASSED | " << (total_tests - passed) << " MISMATCHES\n";
    std::cout << "Exported: web/results.json & web/results.js\n";
    std::cout << "====================================\n";

    return (passed == total_tests) ? 0 : 1;
}