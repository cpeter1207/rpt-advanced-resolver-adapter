/* Supply one deterministic native resolver response without performing DNS I/O. */
#include <assert.h>
#include <resolv.h>
#include <stddef.h>
#include <string.h>

const char fixture_service[] = "_rptadv._tcp.test";

int res_query(const char *name, int query_class, int type, unsigned char *buffer, int capacity)
{
    assert(query_class == ns_c_in && type == ns_t_srv);
    if (strcmp(name, fixture_service) != 0)
        return -1;

    static const unsigned char reply[] = {
        0, 1, 0x81, 0x80, 0, 0, 0, 1, 0, 0, 0, 0,       /* Header */
        0, 0, 33, 0, 1, 0, 0, 0, 60, 0, 14,            /* IN SRV answer */
        0, 0, 0, 1, 0x11, 0xd9,                        /* Priority/weight/port */
        1, 'a', 4, 't', 'e', 's', 't', 0                 /* a.test */
    };
    assert(capacity >= (int)sizeof(reply));
    memcpy(buffer, reply, sizeof(reply));
    return (int)sizeof(reply);
}
