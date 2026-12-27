#include "e.h"
#include <cstdint>
#include <cstdio>

static uintptr_t raw(const std::type_info &ti)
{
    return *reinterpret_cast<const uintptr_t *>(reinterpret_cast<const char *>(&ti) + sizeof(void *));
}

int main()
{
    std::any a = make();
    const std::type_info *volatile pa = &a.type();
    const std::type_info *volatile pb = &typeid(E);
    std::printf("addr %p %p raw %llx %llx direct== %d memory== %d any_cast %d\n", (const void *)pa, (const void *)pb,
                (unsigned long long)raw(*pa), (unsigned long long)raw(*pb), a.type() == typeid(E), *pa == *pb,
                std::any_cast<E>(&a) != nullptr);
}
