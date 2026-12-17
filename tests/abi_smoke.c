/* Offline check of the released descriptor using the actual packaged DSO. */
#include <assert.h>
#include <dlfcn.h>
#include <string.h>
#include "rptadv_resolver_adapter.h"

extern const char fixture_service[];

struct result {
    unsigned int count;
    const char *expected;
};

static void address_sink(void *opaque, const uint8_t *bytes, size_t len)
{
    struct result *result = opaque;
    assert(len == strlen(result->expected));
    assert(memcmp(bytes, result->expected, len) == 0);
    ++result->count;
}

static void srv_sink(void *opaque, const uint8_t *bytes, size_t len, uint16_t port)
{
    assert(port == 4569);
    address_sink(opaque, bytes, len);
}

static void unexpected_srv(void *opaque, const uint8_t *bytes, size_t len, uint16_t port)
{
    (void)opaque;
    (void)bytes;
    (void)len;
    (void)port;
    assert(!"SRV sink must not be called for an oversized DNS label");
}

int main(int argc, char **argv)
{
    assert(argc == 2);
    void *library = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    assert(library);
    const rptadv_resolver_descriptor_v1 *(*descriptor)(void) =
        (const rptadv_resolver_descriptor_v1 *(*)(void))dlsym(
            library, "rptadv_resolver_adapter_descriptor_v1");
    assert(descriptor);
    const rptadv_resolver_descriptor_v1 *api = descriptor();
    assert(api && api->struct_size == sizeof(*api) && api->abi_version == 1);
    assert(memcmp(api->capability, "rptadv.resolver", sizeof(api->capability)) == 0);
    assert(api->create && api->destroy && api->resolve_addresses && api->resolve_srv);
    void *context = NULL;
    assert(api->create(&context) == 0 && context);
    const char *endpoints[] = {"127.0.0.1:4569", "[::1]:4570", "[::ffff:127.0.0.1]:4569"};
    for (size_t i = 0; i < sizeof(endpoints) / sizeof(endpoints[0]); ++i) {
        struct result result = { .expected = endpoints[i] };
        assert(api->resolve_addresses(context, (const uint8_t *)result.expected,
            strlen(result.expected), address_sink, &result) == 0);
        assert(result.count == 1);
    }
    struct result srv = { .expected = "a.test" };
    assert(api->resolve_srv(context, (const uint8_t *)fixture_service,
        strlen(fixture_service), srv_sink, &srv) == 0);
    assert(srv.count == 1);
    uint8_t oversized_label[64];
    memset(oversized_label, 'x', sizeof(oversized_label));
    assert(api->resolve_srv(context, oversized_label, sizeof(oversized_label),
        unexpected_srv, NULL) == 0);
    assert(api->resolve_addresses(NULL, NULL, 1, address_sink, NULL) == -1);
    assert(api->resolve_addresses(NULL, (const uint8_t *)"x", 1, address_sink, NULL) == -1);
    assert(api->resolve_addresses(context, NULL, 0, address_sink, NULL) == 1);
    assert(api->resolve_addresses(context, (const uint8_t *)"x", SIZE_MAX, address_sink, NULL) == -1);
    assert(api->resolve_srv(NULL, (const uint8_t *)"x", 1, unexpected_srv, NULL) == -1);
    assert(api->resolve_srv(context, (const uint8_t *)"x", 1, NULL, NULL) == -1);
    assert(api->create(NULL) == -1);
    api->destroy(NULL);
    api->destroy(context);
    assert(dlclose(library) == 0);
}
