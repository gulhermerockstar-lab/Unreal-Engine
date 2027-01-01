#include "check.h"
#include <cstring>
int main(int argc, char** argv)
{
    int ran = 0, bad = 0;
    for (auto& t : Tests())
    {
        if (argc > 1 && !std::strstr(t.Name, argv[1])) continue;
        const int before = Failures(); const long checks = Checks();
        t.Run(); ++ran;
        const bool ok = Failures() == before; bad += !ok;
        std::printf("%s %s (%ld verificacoes)\n", ok ? "ok    " : "FALHOU", t.Name, Checks() - checks);
    }
    std::printf("%d testes, %d falharam\n", ran, bad);
    return ran == 0 ? 2 : bad ? 1 : 0;
}
