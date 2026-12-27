// Compare the type_info of QXmpp::Xml::Element as created in libQXmppQt6 with the
// executable's typeid(QXmpp::Xml::Element).
#include <QXmppMessage.h>
#include <QXmppXmlElement.h>
#include <QXmppXmlExtensions.h>

#include <QDomDocument>

#include <any>
#include <cstdint>
#include <cstdio>
#include <typeinfo>

static uintptr_t rawName(const std::type_info &ti)
{
    // libc++ layout: vtable pointer, then __type_name (may carry the arm64 non-unique bit)
    return *reinterpret_cast<const uintptr_t *>(reinterpret_cast<const char *>(&ti) + sizeof(void *));
}

static void dump(const char *label, const std::type_info &ti)
{
    std::printf("%-6s type_info %p raw name 0x%llx name %s\n", label, (const void *)&ti,
                (unsigned long long)rawName(ti), ti.name());
}

int main()
{
    QDomDocument doc;
    doc.setContent(QByteArray("<message xmlns='jabber:client'><foo xmlns='urn:test:foo' value='x'/></message>"),
                   QDomDocument::ParseOption::UseNamespaceProcessing);
    QXmppMessage msg;
    msg.parse(doc.documentElement());

    const auto &exe = typeid(QXmpp::Xml::Element);
    dump("exe", exe);
    int n = 0;
    for (const auto &item : msg.extensions()) {
        dump("item", item.type());
        std::printf("item.type() == typeid: %d, any_cast: %p, contains<Element>: %d\n",
                    item.type() == exe, (const void *)std::any_cast<QXmpp::Xml::Element>(&item),
                    msg.extensions().contains<QXmpp::Xml::Element>());
        ++n;
    }
    std::printf("%d items\n", n);

    std::any local = QXmpp::Xml::Element {};
    dump("local", local.type());
    return 0;
}
