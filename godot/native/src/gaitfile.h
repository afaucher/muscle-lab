#pragma once
#include "muscle_body.h"
#include <fstream>
#include <sstream>
inline bool loadGait(const char *file, Gait &g) { std::ifstream f(file); std::string l, k, t; std::vector<std::string> nm; bool ok = false; while (std::getline(f, l)) { std::istringstream z(l); z >> k; if (k == "names") while (z >> t) nm.push_back(t); if (k == "best") for (auto &x : nm) { double v; z >> v; ok = true; for (int i = 0; i < Gait::N; i++) if (x == gaitInfo[i].name) g.data()[i] = v; } } return ok; }
