#pragma once
// Testes minimos, sem dependencias. TEST(Nome) { CHECK(...); NEAR(a, b, tolerancia); }
#include <cmath>
#include <cstdio>
#include <functional>
#include <string>
#include <vector>
struct TestCase { const char* Name; std::function<void()> Run; };
inline std::vector<TestCase>& Tests() { static std::vector<TestCase> T; return T; }
inline int& Failures() { static int F = 0; return F; }
inline long& Checks() { static long C = 0; return C; }
struct TestAdd { TestAdd(const char* N, std::function<void()> R) { Tests().push_back({N, R}); } };
#define TEST(N) static void T_##N(); static TestAdd A_##N(#N, T_##N); static void T_##N()
#define CHECK(C) do { ++Checks(); if (!(C)) { ++Failures(); std::printf("  FALHOU %s:%d  %s\n", __FILE__, __LINE__, #C); } } while (0)
#define NEAR(A, B, T) do { ++Checks(); const double a_ = (A), b_ = (B); if (!(std::fabs(a_ - b_) <= (T))) { ++Failures(); std::printf("  FALHOU %s:%d  %s = %g, esperado %g\n", __FILE__, __LINE__, #A, a_, b_); } } while (0)
