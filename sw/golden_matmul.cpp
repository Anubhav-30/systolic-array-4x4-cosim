#include <array>
#include <cstdint>
#include <iomanip>
#include <iostream>

using MatINT8  = std::array<std::array<int8_t, 4>, 4>;
using MatINT32 = std::array<std::array<int32_t, 4>, 4>;

// Pure software reference: C = A * W
MatINT32 golden_matmul(const MatINT8& A, const MatINT8& W) {
    MatINT32 C{};
    for (int i = 0; i < 4; ++i) {
        for (int j = 0; j < 4; ++j) {
            int32_t acc = 0;
            for (int k = 0; k < 4; ++k) {
                acc += static_cast<int32_t>(A[i][k]) * static_cast<int32_t>(W[k][j]);
            }
            C[i][j] = acc;
        }
    }
    return C;
}

#ifdef STANDALONE_GOLDEN
int main() {
    MatINT8 W = {{
        { 1, -2,  3,  4},
        { 5,  6, -7,  8},
        {-1,  2,  3, -4},
        { 2,  1,  0,  3}
    }};

    MatINT8 A = {{
        { 2,  1, -1,  3},
        { 0,  4,  2, -2},
        { 3, -3,  1,  5},
        { 1,  2,  4, -1}
    }};

    MatINT32 C = golden_matmul(A, W);

    std::cout << "Golden Reference Output C = A * W:\n";
    for (int i = 0; i < 4; ++i) {
        for (int j = 0; j < 4; ++j) {
            std::cout << std::setw(6) << C[i][j] << " ";
        }
        std::cout << "\n";
    }
    return 0;
}
#endif