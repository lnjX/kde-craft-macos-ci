#pragma once
#include <any>
#include <typeinfo>
#include <string>

#define EXPORT __attribute__((visibility("default")))

class EXPORT E
{
public:
    E() = default;
    std::string s;
};

EXPORT std::any make();
